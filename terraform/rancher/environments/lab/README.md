# Rancher Harvester RKE2 Cluster Factory

This root module creates Rancher-managed Harvester RKE2 clusters with Terraform.

The module loads `clusters/*.yaml`, creates deterministic Harvester machine config CRs with the Kubernetes provider, creates Rancher provisioning clusters with the Rancher provider, and stamps the Fleet metadata contract onto each cluster.

## Usage

```bash
cp backend.tf.example backend.tf
cp terraform.tfvars.example terraform.tfvars
export AWS_ACCESS_KEY_ID="<replace-me>"
export AWS_SECRET_ACCESS_KEY="<replace-me>"
export TF_VAR_rancher_token_key="<replace-me>"
terraform init
terraform plan
terraform apply
```

## Remote State

`backend.tf.example` shows an S3-compatible MinIO backend with native lockfile locking. Copy it to `backend.tf` and replace the bucket, key, endpoint, and access credentials for your environment.

## Self-Service Pattern

Port or a human opens a PR that adds one YAML file under `clusters/`. CI runs a Terraform plan on a runner with access to Rancher and the management cluster. After review and merge, CI applies the exact plan artifact.
