# Port Kubernetes Exporter

This Fleet bundle installs the Port Kubernetes exporter on each downstream Harvester RKE2 cluster.

The important part is the `configMap.config` mapping. It does more than list Kubernetes objects:

- creates one `k8s_cluster` entity per downstream cluster using `CLUSTER_NAME`
- relates namespaces and nodes back to that cluster
- maps Deployments, DaemonSets, and StatefulSets as `k8s_workload`
- maps ReplicaSets and Pods so runtime objects can be traced back to their workload
- maps Argo CD Applications from the downstream cluster
- links workloads back to Argo Applications through `argocd.argoproj.io/tracking-id`
- links Argo Applications forward to workloads through `.status.resources`

Replace the `REPLACE_WITH_PORT_*` placeholders with secrets from your secret manager before running this. In a real setup, prefer Vault Secrets Operator or an existing Kubernetes Secret rather than committing Port credentials.
