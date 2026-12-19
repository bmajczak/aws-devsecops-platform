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
      "workdir=$(mktemp -d)",
      "cd \"$workdir\"",
      "archive=helm-v4.1.4-linux-amd64.tar.gz",
      "curl -fsSLO https://get.helm.sh/$archive",
      "echo \"70b2c30a19da4db264dfd68c8a3664e05093a361cefd89572ffb36f8abfa3d09  $archive\" | sha256sum -c -",
      "tar -xzf \"$archive\" linux-amd64/helm",
      "sudo install -m 0755 linux-amd64/helm /usr/local/bin/helm",
      "sudo -Hu jenkins /usr/local/bin/helm version --short",
      "cd / && rm -rf \"$workdir\""
    ]
  }

  provisioner "shell" {
    inline = [
      "sudo install -m 0755 -d /etc/apt/keyrings",
      "sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc",
      "sudo chmod 0644 /etc/apt/keyrings/docker.asc",
      "echo 'deb [arch=amd64 signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu jammy stable' | sudo tee /etc/apt/sources.list.d/docker.list",
      "sudo apt-get update",
      "sudo env DEBIAN_FRONTEND=noninteractive apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin",
      "sudo systemctl enable --now docker",
      "sudo usermod -aG docker jenkins",
      "sudo -Hu jenkins docker version"
    ]
  }

  provisioner "shell" {
    inline = [
      "sudo systemctl stop jenkins || true",
      "sudo rm -rf /tmp/jenkins_setup_scripts"
    ]
  }
}
