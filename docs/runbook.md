# Runbook

## 1. Prepare External Systems

Create or confirm:

- DNS zone for the management and downstream cluster domains.
- Vault reachable from the management cluster.
- Rancher installed on the management cluster.
- Harvester imported into Rancher.
- Harvester cloud credential in Rancher.
- Git credentials that Fleet and Argo CD can use.
- Optional Port GitHub integration for workflow dispatch.

## 2. Configure Vault

```bash
cd terraform/vault/environments/lab
cp backend.tf.example backend.tf
cp terraform.tfvars.example terraform.tfvars
terraform init
terraform plan
terraform apply
```

The Vault layer creates:

- KV v2 mount.
- Management VSO read policy.
- Kubernetes auth backend.
- Kubernetes auth config.
- VSO role bound to expected management namespaces.

## 3. Bootstrap Management Plane

Render the management chart locally first:

```bash
helm template management kubernetes/helm/management
```

Then sync it through management Argo CD or install it with Helm for the first bootstrap. The chart registers the Fleet GitRepos that later target downstream clusters.

## 4. Create A Downstream Cluster

Add one catalog file under:

```text
terraform/rancher/environments/lab/clusters/
```

Run:

```bash
cd terraform/rancher/environments/lab
cp backend.tf.example backend.tf
cp terraform.tfvars.example terraform.tfvars
terraform init
terraform plan
terraform apply
```

Terraform creates deterministic Harvester machine configs and a Rancher provisioning cluster.

## 5. Watch Fleet

After Rancher registers the cluster, Fleet should select it by labels:

```yaml
platform.example.com/family: rke2
platform: harvester
```

Expected bundle order:

1. baseline
2. cert-manager
3. cert-manager-config
4. metallb
5. metallb-config
6. coredns-config
7. argocd-apps
8. port-k8s-exporter
9. observability, when enabled

## 6. Watch Argo CD

Once downstream Argo CD is installed, Fleet creates the root Application using the Terraform-stamped app repo and path annotations. Argo CD then reconciles cluster-specific apps.

## 7. Enable Port Workflows

Import the action JSON under `port/actions/`. Point the action workflow dispatch configuration at your repo and workflow names. The example payloads under `port/payloads/` show the expected shape.

## Validation

Run the local static checks:

```bash
./scripts/verify.sh
```

The script checks Terraform formatting, Helm template rendering, YAML parsing, and obvious private-value leaks.
