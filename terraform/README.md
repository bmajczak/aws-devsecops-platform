# Terraform state

Run commands from this directory with Terraform >= 1.10 and < 2.0.
Confirm the intended AWS identity and region (eu-central-1) first.

## Bootstrap

The bootstrap directory is an independent Terraform root with local state.
Run `terraform -chdir=bootstrap init`, review the bootstrap plan and provision
the bucket through your approved workflow. Keep its local state backed up
securely outside Git. If the bucket exists, reconcile ownership and import
existing resources before managing them. Do not reuse the Ansible bucket.

## Connect the workload

Pause other writers. Back up the local state and its backup separately.
Check the target S3 key and version history, local state lineage, serial,
resource addresses and actual AWS inventory. An empty local state alongside
a populated backup requires investigation. Never blindly restore the backup
or migrate empty state over an existing deployment.

After bootstrap, read the bucket name and verify it matches the intended account.

```sh
bucket=$(terraform -chdir=bootstrap output -raw bucket_name)
```

Choose exactly one path for the default workspace.

- For an existing authoritative S3 state or a confirmed fresh environment,
  run `terraform init -reconfigure -backend-config="bucket=$bucket"`.
- For a verified authoritative local state and an unused destination,
  run `terraform init -migrate-state -backend-config="bucket=$bucket"`.
  Review the migration prompt before accepting.

Verify `terraform state list` against the expected inventory before planning.
The workload now includes RDS and Route 53. Check for existing unmanaged
resources before creation. The database credentials are stored in state.
Limit access to trusted operators and protect historical object versions.

The backend needs bucket listing and read/write access to
`devsec/terraform.tfstate`, plus read/write/delete access to
`devsec/terraform.tfstate.tflock`. See the
[S3 backend documentation](https://developer.hashicorp.com/terraform/language/backend/s3).
