# Webapp deployment

Jenkins runs Helm 4 with release name `app` in the Terraform-managed
namespace `devsecops`. The chart manages the Deployment and a migration Job. Keep the
release name stable to preserve the existing name and pod selector.

The agent needs Helm 4 (Packer installs 4.1.4), kubectl, AWS CLI and Docker.
The checkout must contain both this chart and the application's Dockerfile
at the build context root. The pipeline uses the Jenkins build number as
the ECR image tag.

Before the first deployment, follow the [ESO setup](../../terraform/README.md#external-secrets)
and wait for `db-secret` in the application namespace. Keep credentials out
of chart values. The application reads `connectionString` at process startup.

If Deployment `app` already exists outside Helm, review its selector,
ownership and rendered diff before explicitly migrating it. The pipeline
does not force adoption or delete existing resources.

Preview from the repository root without touching EKS:

```sh
helm lint helm/webapp --strict --set-string image.tag=42
helm template app helm/webapp -n devsecops --set-string image.tag=42
helm template app helm/webapp -n devsecops --is-upgrade --set-string image.tag=43
```

Jenkins waits up to 5 minutes for readiness and requests rollback
on a failed upgrade. No application-level health endpoint is configured.

## Database migrations

Build the image from the WebApp repository root. The SDK stage publishes the
application and creates a framework-dependent EF Core 8 bundle. The runtime
image contains both files, so only deploy tags that include /app/efbundle.

Helm waits for app-migrate before installation and upgrade. The Job reads
db-secret via the environment and applies pending migrations. The database
user must be allowed to create and alter the application schema. Confirm the
target database, migration history and backup before the first deployment.
Keep changes compatible with the previous application version. Helm rollback
does not revert database changes.

Successful Jobs are deleted. Inspect failures before retrying (24-hour TTL,
or until the next deployment removes the previous Job).

```sh
kubectl -n devsecops describe job app-migrate
kubectl -n devsecops logs job/app-migrate
```
