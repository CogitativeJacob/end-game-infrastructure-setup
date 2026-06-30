output "kv_mount_path" {
  value = vault_mount.kv.path
}

output "management_vso_policy_name" {
  value = vault_policy.management_vso.name
}

output "kubernetes_auth_path" {
  value = var.enable_kubernetes_auth ? vault_auth_backend.kubernetes[0].path : null
}
