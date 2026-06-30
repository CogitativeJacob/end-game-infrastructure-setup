# Harvester RKE2 Observability

This bundle mirrors the private setup more closely than a generic app-of-apps list. Fleet renders Argo CD `Application` resources for the upstream observability charts and passes the required custom Helm values through `valuesObject`.

## Sync Order

- `longhorn`: sync wave `-1`
- `kube-prometheus-stack`: sync wave `1`
- `loki`: sync wave `2`
- `tempo`: sync wave `2`
- `grafana-alloy`: sync wave `3`

Longhorn comes first because the rest of the stack expects persistent storage. Prometheus/Grafana come before Loki, Tempo, and Alloy so metrics, dashboards, and remote-write targets are available before agents start sending more data.

## Custom Values

The main values live under `observability`, `repositories`, `chartVersions`, `ingress`, and `cluster`.

Chart-specific escape hatches are available under:

```yaml
extraValues:
  longhorn: {}
  kubePrometheusStack: {}
  loki: {}
  tempoDistributed: {}
  alloy: {}
```

Use those for environment-specific chart values that are not modeled in the public example. For secrets, replace the public placeholders with Vault/VSO-backed values or your preferred external secret mechanism before running this for real.
