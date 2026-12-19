resource "helm_release" "eso" {
  name             = "external-secrets"
  namespace        = local.eso_namespace
  create_namespace = true
  repository       = "https://charts.external-secrets.io"
  chart            = "external-secrets"
  version          = "3.0.0"
  wait             = true

  values = [yamlencode({
    installCRDs     = true
    scopedRBAC      = true
    scopedNamespace = kubernetes_namespace_v1.devsecops.metadata[0].name
    # Reconcile scoped RBAC and restart the controller after namespace recreation.
    podAnnotations = {
      "devsecops/scoped-namespace-uid" = kubernetes_namespace_v1.devsecops.metadata[0].uid
    }
    processPushSecret        = false
    processClusterPushSecret = false
    rbac                     = { serviceAccountTokenCreate = false }
    serviceAccount           = { create = true, name = local.eso_service_account }
  })]

  depends_on = [aws_eks_pod_identity_association.eso]
}

variable "db_secret_property" {
  description = "JSON property containing the connection string, or empty for a plaintext secret."
  type        = string
  default     = "connectionString"
}

resource "helm_release" "webapp_secrets" {
  name      = "webapp-secrets"
  namespace = kubernetes_namespace_v1.devsecops.metadata[0].name
  chart     = "${path.module}/../../helm/webapp-secrets"

  values = [yamlencode({
    region         = var.region
    secretName     = data.aws_secretsmanager_secret.webapp.name
    secretProperty = var.db_secret_property
  })]

  depends_on = [helm_release.eso]
}
