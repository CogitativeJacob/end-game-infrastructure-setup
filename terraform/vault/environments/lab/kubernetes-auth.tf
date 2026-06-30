resource "vault_auth_backend" "kubernetes" {
  count = var.enable_kubernetes_auth ? 1 : 0

  type = "kubernetes"
  path = var.kubernetes_auth_path
}

resource "vault_kubernetes_auth_backend_config" "management" {
  count = var.enable_kubernetes_auth ? 1 : 0

  backend                = vault_auth_backend.kubernetes[0].path
  kubernetes_host        = var.kubernetes_host
  kubernetes_ca_cert     = var.kubernetes_ca_cert
  token_reviewer_jwt     = var.kubernetes_token_reviewer_jwt
  disable_iss_validation = var.kubernetes_disable_iss_validation
}

resource "vault_generic_endpoint" "management_vso_role" {
  count = var.enable_kubernetes_auth ? 1 : 0

  depends_on = [
    vault_kubernetes_auth_backend_config.management,
  ]

  path = "auth/${vault_auth_backend.kubernetes[0].path}/role/${var.vso_role_name}"

  data_json = jsonencode({
    bound_service_account_names      = [var.vso_service_account]
    bound_service_account_namespaces = var.vso_allowed_namespaces
    audience                         = var.vso_token_audience
    policies                         = [vault_policy.management_vso.name]
    token_ttl                        = var.vso_token_ttl
  })
}
