# AWS DevSecOps Platform

This project builds, scans and deploys a .NET 8 web application on Amazon EKS Auto Mode.
Jenkins runs tests and three security scans by default. A deployment publishes the
image to Amazon ECR, runs database migrations and rolls out two application replicas.
An optional read-only demo exposes selected pages through an AWS Application Load Balancer.

**Start here** · [Infrastructure setup](terraform/README.md) · [WebApp source](https://github.com/bmajczak/WebApp/tree/eks) · [Jenkins pipeline](https://github.com/bmajczak/WebApp/blob/eks/Jenkinsfile) · [Helm chart](https://github.com/bmajczak/WebApp/tree/eks/helm/webapp)

## Architecture

The diagram shows a deployment with the public demo enabled in `eu-central-1`.
Solid arrows show delivery and request paths. Dashed arrows show how the
application and migration job receive database credentials.

```mermaid
flowchart TB
    Git["GitHub · WebApp / eks"] -->|Checkout| CI["Jenkins on EC2"]
    CI -->|Push image| ECR["Amazon ECR"]
    CI -->|Deploy with Helm| Release["Helm release · app"]
    Visitor["Demo visitor"] -->|HTTP 80| ALB["Public ALB"]
    subgraph EKS["EKS Auto Mode"]
        subgraph NS["Namespace · devsecops"]
            Job["EF Core migration Job"]
            App["WebApp · 2 replicas"]
            Secret["Secret · db-secret"]
        end
        ESO["External Secrets Operator"]
    end
    Release -->|Pre-install and pre-upgrade| Job
    Release -->|After migration| App
    ECR -->|Same image| Job
    ECR -->|Same image| App
    ALB -->|Pod IPs| App
    App -->|Application data and shared keys| DB["Amazon RDS for PostgreSQL"]
    Job -->|Schema changes| DB
    SM["AWS Secrets Manager"] -.->|EKS Pod Identity| ESO
    ESO -.-> Secret
    Secret -.-> App
    Secret -.-> Job
```

- **Network.** The VPC spans two Availability Zones with two public and two private
  subnets. Jenkins runs in a public subnet. EKS workloads and single-AZ RDS use
  private subnets with one NAT gateway for outbound access. A private Route 53
  record points `db.internal.aws` to RDS.
- **Ingress.** Terraform scopes the [public IngressClass](terraform/kubernetes/ingress.tf)
  to `devsecops`. The demo chart creates an Ingress referencing a ClusterIP Service.
  With IP targets, the ALB routes directly to pod IPs. The Service selects only demo pods.
- **Identity.** The [ESO controller role](terraform/kubernetes/pod-identity.tf)
  can read the application secret through EKS Pod Identity. ESO refreshes it hourly.
  Pods read the connection string at startup and need a rollout after rotation.
- **Application.** Both replicas share ASP.NET Core Data Protection keys in
  PostgreSQL. Liveness checks the process at `/health/live`. Readiness and the ALB
  check database connectivity at `/health/ready`.

## Jenkins workflow

| SCAN_ONLY | PUBLIC_DEMO | Result after a successful run |
| --- | --- | --- |
| `true` (default) | Ignored | Run checks and build locally. Leave ECR, EKS and any existing demo unchanged. |
| `false` | `false` | Publish and deploy privately. Remove the demo Ingress if present. |
| `false` | `true` | Publish and deploy in read-only mode with a billable public HTTP ALB. |

Jenkins checks out the source, runs Gitleaks and Semgrep, lints the chart, runs
xUnit tests, builds the Docker image and scans it with Trivy. The
[scanner script](https://github.com/bmajczak/WebApp/blob/eks/ci/security-scan.sh)
selects metadata for three JSON artifacts in Jenkins.

| Scanner | Scope | Jenkins artifact |
| --- | --- | --- |
| Gitleaks | Git history reachable from HEAD, requires a full checkout | `security-gitleaks.json` |
| Semgrep | C# source under `src/` with the `p/csharp` ruleset | `security-semgrep.json` |
| Trivy | OS packages and application dependencies in the built image | `security-trivy.json` |

**Scans are report-only.** Findings do not block delivery. An incomplete scan marks
its stage unstable and the pipeline continues. Check all three artifacts before
interpreting a successful build as evidence of scan coverage.

For deployments, Jenkins tags the image with the build number. A Helm hook runs
the EF Core migration bundle from that same image before installation or upgrade.
Helm waits up to five minutes for readiness. **Rolling back an application release
does not undo database migrations.** Schema changes must remain compatible with
the previous version.

## Repository map and setup order

This repository owns the infrastructure. The [WebApp repository on the eks branch](https://github.com/bmajczak/WebApp/tree/eks)
owns the application, tests, Dockerfile, Jenkinsfile and application chart.

| Step | Location | Responsibility |
| --- | --- | --- |
| 1 | [Bootstrap](terraform/bootstrap/) | Create the S3 state bucket for a new environment. Back up the local bootstrap state. |
| 2 | [Packer](packer/jenkins.pkr.hcl) | Build the Jenkins AMI with Docker, AWS CLI, kubectl and Helm 4. Supply the external setup scripts repository and administrator credentials securely. |
| 3 | [Infrastructure](terraform/infra/) | Provision networking, IAM, EC2, EKS, RDS and private DNS. |
| 4 | [Kubernetes](terraform/kubernetes/) | Create the namespace, install ESO and configure Pod Identity and the IngressClass. |
| 5 | [Secrets chart](helm/webapp-secrets/) | Terraform installs this chart. Verify the SecretStore and ExternalSecret before deploying. |
| 6 | [Application deployment](https://github.com/bmajczak/WebApp/blob/eks/helm/webapp/README.md) | Configure Jenkins to load the root Jenkinsfile from WebApp's eks branch. Run the default scan first. |

The [Ansible playbook](ansible/playbooks/jenkins.yaml) is also available for
Jenkins configuration through AWS Systems Manager.

### Before provisioning

- Review account-specific AMI ownership, IAM principals, ECR registry and region.
  The deployment expects an existing `devsecops/webapp` ECR repository.
- Follow the [Terraform runbook](terraform/README.md) with Terraform 1.10 or later
  in the 1.x series. Verify the existing bucket and workspace before initializing.
  Infrastructure and Kubernetes use separate S3 state keys with lock files.
- Supply `db_admin_credentials` with `username` and `password` for RDS provisioning.
  Protect all versions of the infrastructure state because it contains credentials.
  Supply `devsecops/rds` with `connectionString` for ESO before provisioning Kubernetes.
- Allow disk space for Docker layers, a temporary image archive and the Trivy database.
  The [Jenkins instance](terraform/infra/jenkins.tf) uses a 30 GiB gp3 root volume.
  After resizing an existing volume, check both the partition and filesystem sizes.

## Verify the optional demo

Use only non-sensitive test data. HTTP is unencrypted. Demo mode also restricts
internal requests to read-only access. After a successful deployment with
`SCAN_ONLY=false` and `PUBLIC_DEMO=true`, confirm the intended Kubernetes context
and run these read-only checks.

```bash
export AWS_CLI_AUTO_PROMPT=off
kubectl config current-context
kubectl -n devsecops get deployment,service,ingress
kubectl -n devsecops get pods -l app=app
```

Once the ALB hostname resolves and targets are healthy, check the public routes.

```bash
host=$(kubectl -n devsecops get ingress app-demo -o jsonpath='{.status.loadBalancer.ingress[0].hostname}')
if [ -n "$host" ]; then
  for route in / /health/live /Account/Login; do
    curl -sS --max-time 10 -o /dev/null -w "$route %{http_code}\\n" "http://$host$route"
  done
fi
```

Expected responses are `200`, `200` and `404` respectively. Use an explicit
`http://` URL because the demo has no HTTPS listener.

To close the demo, deploy with **both parameters set to false** and verify ALB
deletion in AWS. A scan-only build leaves the current release untouched.
Remove the demo before tearing down Kubernetes and infrastructure. EKS, EC2,
RDS, NAT and storage can continue to incur charges after the ALB is gone.

## Current limitations

This is a portfolio environment. Review these settings before deploying it
into an account or using it with sensitive data.

- The [Jenkins security group](terraform/infra/security.tf) allows TCP 8080 from
  all IPv4 addresses. Restrict access before provisioning.
- [Jenkins EKS edit access](terraform/infra/eks.tf) spans the cluster. The
  application and migration job share a database connection string.
- The deployment has two replicas but no resource requests or limits, disruption
  budget or autoscaler. RDS is single-AZ and [skips the final snapshot](terraform/infra/database.tf)
  on deletion. Preserve required data before teardown.
