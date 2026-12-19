resource "kubernetes_namespace_v1" "devsecops" {
  metadata {
    name = "devsecops"
  }
}
