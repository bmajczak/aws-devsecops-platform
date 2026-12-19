locals {
  eso_namespace       = "external-secrets"
  eso_service_account = "external-secrets"
}

variable "db_secret_name" {
  type    = string
  default = "devsecops/rds"
}

# Read only metadata. ESO fetches the value at runtime.
data "aws_secretsmanager_secret" "webapp" {
  name = var.db_secret_name
}

resource "aws_iam_role" "eso" {
  name_prefix = "devsec-eso-"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "pods.eks.amazonaws.com" }
      Action    = ["sts:AssumeRole", "sts:TagSession"]
      Condition = {
        StringEquals = {
          "aws:RequestTag/eks-cluster-arn"            = data.aws_eks_cluster.target.arn
          "aws:RequestTag/kubernetes-namespace"       = local.eso_namespace
          "aws:RequestTag/kubernetes-service-account" = local.eso_service_account
        }
      }
    }]
  })
}

resource "aws_iam_role_policy" "eso" {
  name = "read-webapp-secret"
  role = aws_iam_role.eso.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["secretsmanager:GetSecretValue", "secretsmanager:DescribeSecret"]
      Resource = data.aws_secretsmanager_secret.webapp.arn
    }]
  })
}

# Associate before Helm starts the controller so EKS injects credentials on pod creation.
resource "aws_eks_pod_identity_association" "eso" {
  cluster_name    = data.aws_eks_cluster.target.name
  namespace       = local.eso_namespace
  service_account = local.eso_service_account
  role_arn        = aws_iam_role.eso.arn

  depends_on = [aws_iam_role_policy.eso]
}
