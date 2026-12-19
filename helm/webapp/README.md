# Webapp deployment

Jenkins runs Helm 4 with release name `app` in the Terraform-managed
namespace `devsecops`. The chart manages only the Deployment. Keep the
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

Jenkins waits up to 120 seconds for readiness and requests rollback
on a failed upgrade. No application-level health endpoint is configured.
