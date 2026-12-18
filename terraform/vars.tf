data "aws_ami" "server_ami" {
  most_recent = true

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*"]
  }
  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
  owners = ["099720109477"]
}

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

variable "subnets" {
  type = map(object({
    cidr = string
    az   = string
  }))

  default = {
    subnet1 = {
      cidr = "10.0.1.0/24"
      az   = "eu-central-1a"
    }
    subnet2 = {
      cidr = "10.0.2.0/24"
      az   = "eu-central-1b"
    }
    subnet3 = {
      cidr = "10.0.3.0/24"
      az   = "eu-central-1a"
    }
    subnet4 = {
      cidr = "10.0.4.0/24"
      az   = "eu-central-1b"
    }
  }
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