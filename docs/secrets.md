# Secrets

This project assumes secrets are stored outside Git. The examples include placeholders only.

## Secret Classes

- Rancher API token: local Terraform input or CI secret.
- Rancher kubeconfig: CI secret mounted for the Terraform runner.
- Harvester cloud credential: pre-created in Rancher, referenced by name only.
- Fleet Git credentials: stored in Vault and materialized with VSO.
- Argo CD repo credentials: stored in Vault or managed with sealed/external secret tooling.
- Port credentials: stored in Port/GitHub integration settings, never in repo files.
- Vault token: used only for Terraform bootstrap, not committed.
- CA bundles: public CA certs may be committed only when intentionally public; private CA material should come from Vault or a secret manager.

## Vault Model

Terraform creates:

- `kv` KV v2 mount.
- A read policy scoped to `management/*`.
- Kubernetes auth at `auth/kubernetes`.
- A role for Vault Secrets Operator.

Example secret paths:

```text
kv/management/fleet-git-basic
kv/management/rancher-bootstrap
kv/management/port-k8s-exporter
kv/management/argocd-repo-creds
```

## VSO Pattern

The management chart installs Vault Secrets Operator and token reviewer resources. A `VaultStaticSecret` can then materialize a Kubernetes Secret:

```yaml
apiVersion: secrets.hashicorp.com/v1beta1
kind: VaultStaticSecret
metadata:
  name: fleet-git-basic
  namespace: fleet-local
spec:
  type: kv-v2
  mount: kv
  path: management/fleet-git-basic
  destination:
    name: fleet-git-basic
    create: true
  refreshAfter: 1h
  vaultAuthRef: management-vso
```

## CI Guidance

Store these as CI secrets:

- `RANCHER_API_URL`
- `RANCHER_TOKEN_KEY`
- `RANCHER_KUBECONFIG_B64`
- `VAULT_ADDR`
- `VAULT_TOKEN`
- remote-state access keys

Prefer short-lived tokens and rotate anything used during bootstrap once the platform is stable.
