# Architecture

This platform is a self-hosted internal developer platform foundation. It combines infrastructure-as-code, cluster management, GitOps, secret delivery, and software catalog workflows without making any single tool responsible for everything.

The central rule is ownership separation:

- Terraform owns durable infrastructure and API-backed lifecycle.
- Rancher owns downstream Kubernetes provisioning.
- Harvester supplies the VM substrate for RKE2 nodes.
- Fleet owns cluster baselines once Rancher has registered the cluster.
- Argo CD owns application delivery after the platform baseline exists.
- Vault and Vault Secrets Operator own runtime secret delivery.
- Port owns self-service request surfaces and catalog inventory.

## Control Plane

The management cluster is the steady platform control plane. It runs or coordinates:

- Rancher for cluster lifecycle and Fleet registration.
- Fleet for downstream bundle targeting.
- Argo CD for management chart bootstrap.
- Vault Secrets Operator for Vault-backed Kubernetes secrets.
- Git credentials and token reviewer plumbing needed by platform reconcilers.

The management chart is intentionally narrow. It installs Rancher-related resources, Fleet `GitRepo` registrations, Vault Secrets Operator, token reviewer resources, and Git credential shapes. It does not create downstream clusters. That boundary keeps cluster lifecycle in Terraform where plan and apply semantics are visible.

## Cluster Lifecycle

The Rancher Terraform root is a cluster factory. It reads `clusters/*.yaml`, merges those catalog documents with optional Terraform variable overrides, creates deterministic Harvester machine config CRs through the Kubernetes provider, and then creates Rancher provisioning clusters through the Rancher provider.

The catalog file is the reviewable contract for one cluster. It includes:

- Environment and base DNS domain.
- App handoff path and Git repo.
- MetalLB address ranges.
- Observability enablement and object storage settings.
- Harvester image, network, namespace, and cloud credential reference.
- RKE2 version, DNS settings, metrics flags, and machine pools.

Terraform also stamps labels and annotations onto the Rancher cluster. Those values are the contract Fleet reads later.

## Fleet Metadata Contract

Fleet target selection stays simple because Terraform does the hard work before Fleet sees the cluster.

Example labels:

```yaml
cluster: example-rke2
environment: lab
platform: harvester
platform.example.com/family: rke2
platform.example.com/observability: enabled
```

Example annotations:

```yaml
platform.example.com/base-domain: example.com
platform.example.com/k8s-domain: example-rke2.k8s.example.com
platform.example.com/argo-domain: argo-cd.example-rke2.k8s.example.com
platform.example.com/apps-path: kubernetes/helm/example-rke2-apps
platform.example.com/apps-repo-url: https://github.com/example/end-game-infrastructure-setup.git
platform.example.com/apps-target-revision: main
platform.example.com/cluster-issuer: vault-acme
platform.example.com/ingress-class: nginx
platform.example.com/metallb-addresses: '["192.0.2.200-192.0.2.210"]'
```

Fleet bundles consume this metadata with selectors and template interpolation. For example, the MetalLB config bundle reads the MetalLB range from a cluster annotation, while the downstream Argo app bundle reads the app repo and app path from annotations.

## Baseline Flow

Rancher creates and registers the downstream cluster first. Fleet then applies bundles in a staged way:

1. Core namespaces, repo credentials, and ingress service defaults.
2. Controller bundles such as cert-manager and MetalLB.
3. Configuration bundles such as ClusterIssuer, IPAddressPool, L2Advertisement, and CoreDNS config.
4. Downstream Argo CD.
5. Argo Application handoff for cluster-specific apps.
6. Port Kubernetes exporter and optional observability bundles.

The config bundles use `dependsOn` so CRs are not applied before their controllers exist.

## Argo Handoff

Argo CD is not the cluster factory. It starts owning application state only after the cluster exists and Fleet has installed Argo.

The downstream handoff pattern is:

```text
Terraform cluster catalog
  -> Fleet installs Argo CD
  -> Fleet creates app-of-apps Application from cluster annotations
  -> Argo reconciles kubernetes/helm/<cluster>-apps
```

That keeps platform bootstrap predictable while still letting application delivery use normal GitOps flows.

## Secrets

Vault is the secret source of truth. Terraform configures Vault KV and Kubernetes auth. The management chart installs Vault Secrets Operator and token reviewer resources. Fleet Git credentials, Rancher bootstrap secrets, and exporter credentials should be materialized by VSO rather than committed as static Kubernetes Secrets.

The reference includes example values and VSO shapes, but intentionally does not include real credentials or a real CA bundle.

## Port Layer

Port is the IDP front door and the inventory plane. The actions in this reference do not directly mutate infrastructure APIs. They dispatch workflows that write Git changes:

- Create Rancher cluster: writes one cluster catalog YAML file and scaffolds the app chart path.
- Create Harvester VM: writes one Fleet-managed VM definition.
- Create Argo Application: writes an Application manifest into the selected cluster app chart.

Port data-source mappings and the Port Kubernetes exporter map Kubernetes and Argo state back into the catalog. The result is a loop where users request intent through Port, Git stores desired state, reconcilers apply it, and Port reflects the actual state.

## Why This Shape Works

The platform avoids the common trap of forcing every concern through one reconciler. Cluster creation, app delivery, secret delivery, and inventory all have different failure modes. Terraform gives reviewable plans for durable infrastructure. Fleet gives Rancher-native cluster targeting. Argo gives application teams a familiar GitOps delivery model. Vault gives central secret governance. Port gives a user-facing API without bypassing the controls underneath.
