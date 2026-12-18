packer {
  required_plugins {
    amazon = {
      source  = "github.com/hashicorp/amazon"
      version = "~> 1"
    }
  }
}

variable "jenkins_scripts_repo" {
  type = string
}

variable "jenkins_scripts_ref" {
  type    = string
  default = "main"
}

variable "jenkins_admin_user" {
  type    = string
  default = "admin"
}

variable "jenkins_admin_password" {
  type      = string
  sensitive = true
}

source "amazon-ebs" "jenkins" {
  region        = "eu-central-1"
  instance_type = "t3.medium"

  source_ami_filter {
    filters = {
      name                = "ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*"
      virtualization-type = "hvm"
      root-device-type    = "ebs"
    }

    owners      = ["099720109477"]
    most_recent = true
  }

  ssh_username = "ubuntu"
  ami_name     = "jenkins-ubuntu-22.04-{{timestamp}}"

  tags = {
    Name      = "jenkins"
    ManagedBy = "packer"
  }
}

build {
  sources = ["source.amazon-ebs.jenkins"]

  provisioner "shell" {
    inline = [
      "sudo env DEBIAN_FRONTEND=noninteractive apt-get update",
      "sudo env DEBIAN_FRONTEND=noninteractive apt-get install -y git ca-certificates curl bash",
      "git clone --branch '${var.jenkins_scripts_ref}' '${var.jenkins_scripts_repo}' /tmp/jenkins_setup_scripts",
      "cd /tmp/jenkins_setup_scripts"
    ]
  }

  provisioner "shell" {
    environment_vars = [
      "JENKINS_ADMIN_USER=${var.jenkins_admin_user}",
      "JENKINS_ADMIN_PASSWORD=${var.jenkins_admin_password}",
      "RUN_INITIAL_SETUP=true",
      "INSTALL_PLUGINS=true",
      "CONFIGURE_ROOT_URL=false"
    ]

    inline = [
      "cd /tmp/jenkins_setup_scripts",
      "chmod +x *.sh",
      "echo \"Jenkins user: $JENKINS_ADMIN_USER\"",
      "if [ -n \"$JENKINS_ADMIN_PASSWORD\" ]; then echo 'Jenkins password: SET'; else echo 'Jenkins password: EMPTY'; exit 1; fi",
      "bash -n jenkins_common.sh",
      "bash -n jenkins_setup.sh",
      "bash -n jenkins_unlock.sh",
      "bash -n jenkins_plugins.sh",
      "bash ./jenkins_setup.sh",

      # kubectl
      "sudo mkdir -p /etc/apt/keyrings",
      "curl -fsSL https://pkgs.k8s.io/core:/stable:/v1.34/deb/Release.key | sudo gpg --dearmor -o /etc/apt/keyrings/kubernetes-apt-keyring.gpg",
      "echo 'deb [signed-by=/etc/apt/keyrings/kubernetes-apt-keyring.gpg] https://pkgs.k8s.io/core:/stable:/v1.34/deb/ /' | sudo tee /etc/apt/sources.list.d/kubernetes.list",
      "sudo env DEBIAN_FRONTEND=noninteractive apt-get update",
      "sudo env DEBIAN_FRONTEND=noninteractive apt-get install -y kubectl",

      "sudo env DEBIAN_FRONTEND=noninteractive apt-get install -y unzip",
      "curl -fsSL https://awscli.amazonaws.com/v2/install.sh | sudo bash -s -- --system"
    ]
  }

  provisioner "shell" {
    inline = [
      "sudo systemctl stop jenkins || true",
      "sudo rm -rf /tmp/jenkins_setup_scripts"
    ]
  }
}