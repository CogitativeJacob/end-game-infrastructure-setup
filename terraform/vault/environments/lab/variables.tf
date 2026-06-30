variable "vault_addr" {
  type        = string
  description = "Vault API address. Authentication should be supplied with VAULT_TOKEN."
  default     = "https://vault.example.com:8200"
}

variable "vault_skip_tls_verify" {
  type        = bool
  description = "Skip Vault TLS verification. Keep false once Vault has a trusted certificate."
  default     = false
}

variable "vault_namespace" {
  type        = string
  description = "Optional Vault Enterprise namespace."
  default     = null
}

variable "kv_mount_path" {
  type        = string
  description = "KV v2 mount path used for platform and app secrets."
  default     = "kv"
}

variable "management_secret_prefix" {
  type        = string
  description = "KV path prefix that the management VSO role can read."
  default     = "management"
}

variable "vso_policy_name" {
  type        = string
  description = "Vault policy name for the management Vault Secrets Operator role."
  default     = "management-vso"
}

variable "enable_kubernetes_auth" {
  type        = bool
  description = "Enable and configure Kubernetes auth for management Vault Secrets Operator."
  default     = false
}

variable "kubernetes_auth_path" {
  type        = string
  description = "Vault auth mount path for Kubernetes auth."
  default     = "kubernetes"
}

variable "kubernetes_host" {
  type        = string
  description = "Management Kubernetes API server URL."
  default     = null
}

variable "kubernetes_ca_cert" {
  type        = string
  description = "PEM encoded management Kubernetes API CA certificate."
  default     = null
}

variable "kubernetes_token_reviewer_jwt" {
  type        = string
  description = "JWT for Vault to call TokenReview against the management cluster."
  sensitive   = true
  default     = null
}

variable "kubernetes_disable_iss_validation" {
  type        = bool
  description = "Disable issuer validation for Kubernetes auth."
  default     = true
}

variable "vso_role_name" {
  type        = string
  description = "Vault Kubernetes auth role consumed by the management chart defaultAuthMethod."
  default     = "management-vso"
}

variable "vso_service_account" {
  type        = string
  description = "ServiceAccount allowed to authenticate through the default VSO role."
  default     = "default"
}

variable "vso_allowed_namespaces" {
  type        = list(string)
  description = "Namespaces allowed by the default VSO Kubernetes auth role."
  default = [
    "argocd",
    "cattle-system",
    "fleet-default",
    "fleet-local",
    "vault-secrets-operator",
  ]
}

variable "vso_token_audience" {
  type        = string
  description = "Audience expected on VSO service account tokens."
  default     = "vault"
}

variable "vso_token_ttl" {
  type        = string
  description = "TTL for tokens issued through the management VSO Kubernetes auth role."
  default     = "1h"
}
