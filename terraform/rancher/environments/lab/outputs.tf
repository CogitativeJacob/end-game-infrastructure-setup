output "cluster_ids" {
  description = "Rancher management cluster IDs keyed by cluster name once Rancher creates the backing v1 cluster."
  value       = { for name, cluster in rancher2_cluster_v2.harvester_rke2 : name => try(cluster.cluster_v1_id, null) }
}

output "cluster_names" {
  description = "Terraform-owned Rancher downstream cluster names."
  value       = keys(rancher2_cluster_v2.harvester_rke2)
}

output "machine_config_names" {
  description = "Deterministic Rancher machine config names keyed by cluster/pool."
  value       = { for key, pool in local.cluster_machine_pools : key => pool.machine_config_name }
}

output "fleet_cluster_contract" {
  description = "Labels and annotations Fleet uses to apply downstream baseline bundles."
  value = {
    for name, cluster in local.clusters : name => {
      labels = {
        cluster                                  = cluster.name
        environment                              = cluster.environment
        platform                                 = cluster.platform
        "${local.contract_prefix}/family"        = cluster.family
        "${local.contract_prefix}/observability" = cluster.observability.enabled ? "enabled" : "disabled"
      }
      annotations = {
        "${local.contract_prefix}/base-domain"                           = cluster.base_domain
        "${local.contract_prefix}/k8s-domain"                            = cluster.k8s_domain
        "${local.contract_prefix}/argo-domain"                           = cluster.argo_domain
        "${local.contract_prefix}/apps-path"                             = cluster.apps_path
        "${local.contract_prefix}/apps-repo-url"                         = cluster.apps_repo_url
        "${local.contract_prefix}/apps-target-revision"                  = cluster.apps_revision
        "${local.contract_prefix}/cert-email"                            = cluster.cert_email
        "${local.contract_prefix}/ingress-class"                         = cluster.ingress_class
        "${local.contract_prefix}/cluster-issuer"                        = cluster.cluster_issuer
        "${local.contract_prefix}/metallb-addresses"                     = jsonencode(cluster.metallb_addresses)
        "${local.contract_prefix}/observability-storage-class"           = cluster.observability.storage_class
        "${local.contract_prefix}/observability-object-storage-endpoint" = cluster.observability.object_storage.endpoint
        "${local.contract_prefix}/observability-object-storage-region"   = cluster.observability.object_storage.region
        "${local.contract_prefix}/observability-object-storage-insecure" = tostring(cluster.observability.object_storage.insecure)
      }
    }
  }
}
