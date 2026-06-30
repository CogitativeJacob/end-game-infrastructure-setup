provider "rancher2" {
  api_url    = var.rancher_api_url
  token_key  = var.rancher_token_key
  access_key = var.rancher_access_key
  secret_key = var.rancher_secret_key
  insecure   = var.rancher_insecure
}

provider "kubernetes" {
  config_path    = var.kubeconfig_path
  config_context = var.kube_context
}
