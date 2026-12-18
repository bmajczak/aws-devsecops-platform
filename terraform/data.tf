data "aws_ami" "jenkins_ami" {
  most_recent = true

  filter {
    name   = "name"
    values = ["jenkins-ubuntu-22.04-*"]
  }
  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
  owners = ["332428815411"]
}

data "aws_secretsmanager_secret" "db_admin_credentials" {
  name = "db_admin_credentials"
}

data "aws_secretsmanager_secret_version" "db_admin_credentials" {
  secret_id = data.aws_secretsmanager_secret.db_admin_credentials.id
}

locals {
  db_creds = jsondecode(data.aws_secretsmanager_secret_version.db_admin_credentials.secret_string)
}
