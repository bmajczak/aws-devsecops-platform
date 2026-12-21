# Terraform roots

Run the commands below from `terraform/` using Terraform >= 1.10 and < 2.0.
Always select a root with `-chdir`. Confirm the AWS identity, region and workspace.

| Root | Purpose | Default workspace state |
| --- | --- | --- |
| bootstrap | State bucket | Local, keep a secure backup |
| infra | AWS infrastructure including EKS | S3 `devsec/terraform.tfstate` |
| kubernetes | Namespace, ESO, its IAM role and Pod Identity | S3 `devsec/kubernetes/terraform.tfstate` |

## Existing deployment

Moving the AWS files into infra preserves all resource addresses. Use the
original bucket and workspace. No state move is needed for an existing S3
deployment. Leave legacy local state and backup files in the parent directory
untouched. If local state is authoritative, reconcile it before proceeding.

Set `TF_STATE_BUCKET` to the verified existing bucket. If bootstrap state is
available locally, use `terraform -chdir=bootstrap output -raw bucket_name`
to check its name. For a new environment provision bootstrap first.

```sh
terraform -chdir=infra init -backend-config="bucket=${TF_STATE_BUCKET:?Set the state bucket}"
terraform -chdir=infra state list
```

Check the inventory before planning. Stop if an existing environment shows
empty state. Protect all versions of the infrastructure state, which contains
database credentials. Each root needs bucket listing, read/write access to its
state key and read/write/delete access to its corresponding .tflock object.

## Kubernetes

Provision infra first. Use AWS CLI and Terraform with the same AWS identity.
It needs eks:DescribeCluster, network access to the EKS API and Kubernetes
permissions to manage namespaces. Defaults are eks_cluster in eu-central-1.
Override cluster_name and region together as needed. The provider obtains
short-lived tokens using AWS CLI without reading the infrastructure state.

```sh
terraform -chdir=kubernetes init -backend-config="bucket=${TF_STATE_BUCKET:?Set the state bucket}"
terraform -chdir=kubernetes state list
```

If devsecops already exists and should be managed here, verify ownership
and import it once before applying changes.

```sh
terraform -chdir=kubernetes import kubernetes_namespace_v1.devsecops devsecops
```

Review each root independently. For teardown, handle Kubernetes before infra
while the API is reachable. Deleting a namespace deletes its contents,
including workloads deployed outside Terraform.

## External Secrets

The kubernetes root installs ESO and its CRDs, then the local webapp-secrets
chart. It also owns the dedicated IAM role and EKS Pod Identity association
so the controller starts after the association exists. EKS Auto Mode provides
the Pod Identity agent. The controller runs as external-secrets/external-secrets
and watches devsecops. Restrict who can create pods in the controller namespace.

Use the existing backend and workspace. Run `terraform -chdir=kubernetes init`
to install the Helm provider after the initial backend setup. Review the
kubernetes plan before deployment. The caller needs IAM role management,
iam:PassRole, EKS Pod Identity association permissions, secret metadata access
and permission to install cluster-wide CRDs, webhooks and RBAC. Check for
existing ESO installations and db-secret ownership before provisioning.

Secrets Manager must contain devsecops/rds with the JSON field connectionString.
Only metadata is read by Terraform. For a customer-managed KMS key, grant
the controller role kms:Decrypt on that key and check its key policy.

After provisioning, verify synchronization before starting Jenkins:

```sh
kubectl -n devsecops wait --for=condition=Ready secretstore/webapp-aws --timeout=180s
kubectl -n devsecops wait --for=condition=Ready externalsecret/db-secret --timeout=180s
kubectl -n devsecops get secret db-secret -o 'go-template={{if .data.connectionString}}present{{else}}missing{{end}}{{"\n"}}'
```

ESO refreshes hourly. After rotation, verify synchronization and restart
the application pods through a controlled rollout to reload the environment.
Deleting the ExternalSecret also removes its owned Kubernetes Secret.

## Public HTTP demo (EKS Auto Mode)

The infra root tags public and private subnets for load balancer discovery.
After EKS is active, the kubernetes root installs the webapp-public IngressClass
and IngressClassParams scoped to devsecops. They require the EKS Auto Mode API.
The class itself does not provision a load balancer.

Deploy the updated WebApp release with PUBLIC_DEMO enabled only for anonymous
test data. EKS will create a billable internet-facing ALB. Before removing
the cluster, disable the demo in Jenkins or uninstall the application first.
Wait for the ALB to disappear in AWS before destroying the Kubernetes and
infrastructure roots. This avoids orphaning billable resources.
