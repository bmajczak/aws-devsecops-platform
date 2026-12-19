# Terraform roots

Run the commands below from `terraform/` using Terraform >= 1.10 and < 2.0.
Always select a root with `-chdir`. Confirm the AWS identity, region and workspace.

| Root | Purpose | Default workspace state |
| --- | --- | --- |
| bootstrap | State bucket | Local, keep a secure backup |
| infra | AWS infrastructure including EKS | S3 `devsec/terraform.tfstate` |
| kubernetes | Resources inside the existing EKS cluster | S3 `devsec/kubernetes/terraform.tfstate` |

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
