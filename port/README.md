# Port IDP Examples

These examples show the Port layer without embedding private integration IDs.

- `actions/create-rancher-cluster.json` dispatches a workflow that writes a Terraform cluster catalog file and opens a PR.
- `actions/create-harvester-vm.json` dispatches a workflow that writes a Fleet-managed VM request and opens a PR.
- `actions/create-argo-application.json` dispatches a workflow that writes an Argo CD Application manifest under the selected cluster app path.
- `data-source-configs/` maps Kubernetes and Argo CD state back into Port blueprints.

The action examples intentionally mutate Git, not Rancher, Harvester, or Kubernetes APIs directly.
