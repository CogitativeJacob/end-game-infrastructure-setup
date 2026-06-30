provider "vault" {
  address         = var.vault_addr
  skip_tls_verify = var.vault_skip_tls_verify
  namespace       = var.vault_namespace
}
