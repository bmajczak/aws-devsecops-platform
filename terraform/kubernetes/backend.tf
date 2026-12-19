terraform {
  backend "s3" {
    # Supply the bucket name from the separate bootstrap configuration.
    key          = "devsec/kubernetes/terraform.tfstate"
    region       = "eu-central-1"
    encrypt      = true
    use_lockfile = true
  }
}
