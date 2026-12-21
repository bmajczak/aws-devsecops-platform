# Auto Mode provisions the ALB only when an Ingress uses this class.
resource "kubernetes_manifest" "webapp_alb_params" {
  manifest = {
    apiVersion = "eks.amazonaws.com/v1"
    kind       = "IngressClassParams"
    metadata   = { name = "webapp-public" }
    spec = {
      scheme = "internet-facing"
      namespaceSelector = {
        matchLabels = {
          "kubernetes.io/metadata.name" = kubernetes_namespace_v1.devsecops.metadata[0].name
        }
      }
    }
  }
}

resource "kubernetes_ingress_class_v1" "webapp_public" {
  metadata {
    name = "webapp-public"
  }
  spec {
    controller = "eks.amazonaws.com/alb"
    parameters {
      api_group = "eks.amazonaws.com"
      kind      = "IngressClassParams"
      name      = kubernetes_manifest.webapp_alb_params.manifest.metadata.name
      scope     = "Cluster"
    }
  }
}
