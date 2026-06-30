# Decisions

## Terraform Owns Rancher Cluster Lifecycle

Raw YAML and blind GitOps reconciliation were useful for proving the flow, but downstream cluster lifecycle is durable infrastructure. Rancher provisioning clusters, machine pools, cloud credential references, Harvester machine configs, and metadata contracts need plan/review/apply semantics.

Decision: keep cluster catalog files in Git, but let Terraform read them and create Rancher resources.

## Fleet Owns Cluster Baselines

Fleet is already tied to Rancher cluster registration and target selection. It is the right layer for "every Harvester RKE2 cluster needs these platform pieces" work.

Decision: use Fleet for cert-manager, MetalLB, CoreDNS config, downstream Argo CD, Port exporter, and optional observability handoff.

## Argo CD Owns Applications

Argo CD should not be responsible for creating the cluster it runs inside. It should own application delivery after the platform baseline exists.

Decision: Fleet installs downstream Argo CD and creates a root Application from Terraform-stamped annotations.

## Metadata Is A Contract

Labels and annotations are not decoration. They are the handoff between Terraform and Fleet/Argo.

Decision: put environment, platform, family, observability, DNS, ingress, cert-manager, MetalLB, app repo, and app path values on the Rancher cluster.

## Vault Secrets Operator Is The Kubernetes Secret Path

Committed Secrets are acceptable only as public examples with fake values. Real credentials should live in Vault and materialize through VSO.

Decision: configure Vault KV and Kubernetes auth with Terraform, install VSO from the management chart, and use `VaultStaticSecret` style resources for runtime credentials.

## Port Dispatches Git Workflows

The IDP should not sidestep IaC review for risky mutations.

Decision: Port actions dispatch workflows that write Git changes and open pull requests. Terraform plan/apply and GitOps reconcilers remain the mutation path.

## Public Examples Teach The Pattern

The public repo should be useful without exposing topology.

Decision: keep realistic code shape, but replace private domains, IPs, credential IDs, CA material, and repository names with neutral example values.
