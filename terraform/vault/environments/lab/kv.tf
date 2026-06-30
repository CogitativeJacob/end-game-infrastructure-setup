resource "vault_mount" "kv" {
  path        = var.kv_mount_path
  type        = "kv"
  description = "KV v2 secrets for platform and application consumers."

  options = {
    version = "2"
  }
}

resource "vault_policy" "management_vso" {
  name = var.vso_policy_name

  policy = <<EOT
path "${vault_mount.kv.path}/data/${var.management_secret_prefix}/*" {
  capabilities = ["read"]
}

path "${vault_mount.kv.path}/metadata/${var.management_secret_prefix}/*" {
  capabilities = ["read", "list"]
}
EOT
}
