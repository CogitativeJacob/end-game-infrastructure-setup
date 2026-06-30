# Vault Bootstrap

This root module creates the minimum Vault shape needed by the management cluster:

- KV v2 mount for platform secrets.
- Management VSO policy.
- Optional Kubernetes auth backend.
- VSO role bound to management namespaces.

Set `VAULT_TOKEN` in your shell or CI runner before planning. Keep the token short lived and rotate it after bootstrap.
