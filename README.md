# End Game Infrastructure Setup

This is a public-safe reference implementation for a self-hosted platform engineering stack built around Terraform, Rancher, Harvester, Fleet, Argo CD, Vault Secrets Operator, and Port.

The original implementation lives in a private infrastructure repository. This folder keeps the architecture and implementation style while replacing domains, IP addresses, repository URLs, cloud credential names, Vault paths, tokens, certificates, and account-specific values with examples.

## What This Builds

The reference shows the full control loop:

```text
Port action or Git change
  -> cluster catalog YAML under terraform/rancher/environments/lab/clusters/
  -> Terraform plan, review, apply
  -> Rancher creates a Harvester-backed RKE2 cluster
  -> Terraform stamps the Fleet metadata contract
  -> Fleet installs downstream platform baselines
  -> Fleet installs downstream Argo CD and app handoff Applications
  -> Argo CD reconciles cluster-specific apps
  -> Port data sources map Kubernetes and Argo state back into the catalog
```

Terraform owns durable lifecycle. Fleet owns downstream baseline rollout after the cluster exists. Argo CD owns applications. Vault and Vault Secrets Operator keep credentials out of committed manifests. Port is the self-service and inventory layer over the top.

## Layout

```text
terraform/rancher/environments/lab/   Rancher/Harvester RKE2 cluster factory.
terraform/vault/environments/lab/     Vault KV and Kubernetes auth for VSO.
kubernetes/helm/management/           Management chart for Rancher, Fleet GitRepos, and VSO.
kubernetes/fleet-bundles/harvester-rke2/
                                      Fleet baseline, platform, Argo, exporter, and observability bundles.
kubernetes/fleet-bundles/harvester-vms/
                                      Fleet-managed Harvester VM vending example.
port/                                 Port actions, payload examples, and data-source mappings.
.github/scripts/                     Python renderers used by self-service workflows.
.github/workflows/                   Port-dispatched PR workflows and Rancher Terraform plan/apply gates.
docs/                                 Architecture, runbook, secrets, decisions, and project hub summary.
scripts/verify.sh                     Static formatting and render checks.
```

## Prerequisites

- A management Kubernetes cluster with Argo CD installed or ready to install.
- Rancher installed on the management cluster.
- Harvester imported into Rancher.
- A Rancher cloud credential for Harvester VM provisioning.
- Vault reachable from the management cluster.
- Vault Kubernetes auth configured, or ready to be configured by `terraform/vault`.
- DNS that can resolve Rancher and downstream app hostnames.
- A Git host that can run Terraform plan/apply workflows on a runner with management-cluster access.
- Optional Port account if you want the self-service actions and inventory mappings.

## Quick Start

1. Replace placeholders:

   ```bash
   rg "example.com|platform.example.com|192.0.2.|198.51.100.|203.0.113.|<replace-me>|REPLACE_WITH" public/end-game-infrastructure-setup
   ```

2. Configure Vault:

   ```bash
   cd public/end-game-infrastructure-setup/terraform/vault/environments/lab
   cp terraform.tfvars.example terraform.tfvars
   cp backend.tf.example backend.tf
   terraform init
   terraform plan
   ```

3. Bootstrap or sync the management chart:

   ```bash
   helm template management ../../../../kubernetes/helm/management
   ```

4. Add or edit a cluster catalog file:

   ```bash
   cd public/end-game-infrastructure-setup/terraform/rancher/environments/lab
   cp terraform.tfvars.example terraform.tfvars
   cp backend.tf.example backend.tf
   terraform init
   terraform plan
   ```

5. Let Rancher register the downstream cluster, then let Fleet apply the selected bundles.

## Replace Before Running

Search for and replace:

- `example.com`
- `platform.example.com`
- `https://github.com/example/end-game-infrastructure-setup.git`
- `https://rancher.management.k8s.example.com`
- `https://vault.example.com:8200`
- `192.0.2.0/24`, `198.51.100.0/24`, and `203.0.113.0/24` sample ranges
- `cattle-global-data:cc-example`
- `<replace-me>`
- `REPLACE_WITH_*`

Do not commit real Terraform state config, kubeconfigs, Rancher API tokens, cloud credential IDs, Vault root tokens, CA private keys, Port credentials, or private repository credentials.

## More Detail

- [docs/architecture.md](docs/architecture.md) explains the platform layers and handoffs.
- [docs/decisions.md](docs/decisions.md) captures the main design choices.
- [docs/runbook.md](docs/runbook.md) gives the apply order and verification flow.
- [docs/secrets.md](docs/secrets.md) describes the Vault/VSO secret model.
- [docs/project-hub/summary.md](docs/project-hub/summary.md) summarizes the private project hub scope without copying the vault.
