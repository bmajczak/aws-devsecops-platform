# DevSec infrastructure

- [Terraform](terraform/README.md) manages the state bucket, AWS resources,
  Kubernetes namespace and External Secrets Operator.
- [webapp-secrets](helm/webapp-secrets) defines the database secret sync.
  Terraform installs this chart before application deployment.
- [Packer](packer/jenkins.pkr.hcl) builds the Jenkins machine image.
- [Ansible](ansible/) contains the Jenkins configuration playbook.

The WebApp repository owns the Dockerfile, Jenkinsfile and application Helm
chart, including the EF migration Job. Configure Jenkins to load Jenkinsfile
from the WebApp repository root.
