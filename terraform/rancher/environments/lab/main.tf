locals {
  contract_prefix = "platform.example.com"
  defaults        = var.cluster_defaults

  cluster_catalog_files = fileset(path.module, "clusters/*.yaml")
  cluster_catalog = merge(
    {},
    [
      for catalog_file in local.cluster_catalog_files : {
        trimsuffix(basename(catalog_file), ".yaml") = yamldecode(file("${path.module}/${catalog_file}"))
      }
    ]...
  )
  cluster_inputs = merge(local.cluster_catalog, var.clusters)

  clusters = {
    for cluster_name, cluster in local.cluster_inputs : cluster_name => {
      name              = cluster_name
      namespace         = coalesce(try(cluster.namespace, null), local.defaults.namespace)
      environment       = cluster.environment
      platform          = coalesce(try(cluster.platform, null), local.defaults.platform)
      family            = coalesce(try(cluster.family, null), local.defaults.family)
      base_domain       = cluster.base_domain
      k8s_domain        = coalesce(try(cluster.k8s_domain, null), "${cluster_name}.k8s.${cluster.base_domain}")
      argo_domain       = coalesce(try(cluster.argo_domain, null), "argo-cd.${coalesce(try(cluster.k8s_domain, null), "${cluster_name}.k8s.${cluster.base_domain}")}")
      apps_path         = coalesce(try(cluster.apps_path, null), "kubernetes/helm/${cluster_name}-apps")
      apps_repo_url     = coalesce(try(cluster.apps.repo_url, null), local.defaults.apps.repo_url)
      apps_revision     = coalesce(try(cluster.apps.target_revision, null), local.defaults.apps.target_revision)
      cert_email        = coalesce(try(cluster.cert_manager.email, null), "platform@example.com")
      ingress_class     = coalesce(try(cluster.ingress.class_name, null), local.defaults.ingress.class_name)
      cluster_issuer    = coalesce(try(cluster.ingress.cluster_issuer, null), local.defaults.ingress.cluster_issuer)
      metallb_addresses = try(cluster.metallb.addresses, [])
      observability = {
        enabled       = coalesce(try(cluster.observability.enabled, null), local.defaults.observability.enabled)
        storage_class = coalesce(try(cluster.observability.storage_class, null), local.defaults.observability.storage_class)
        object_storage = {
          endpoint = coalesce(try(cluster.observability.object_storage.endpoint, null), local.defaults.observability.object_storage.endpoint)
          region   = coalesce(try(cluster.observability.object_storage.region, null), local.defaults.observability.object_storage.region)
          insecure = coalesce(try(cluster.observability.object_storage.insecure, null), local.defaults.observability.object_storage.insecure)
        }
      }
      harvester = {
        vm_namespace                 = coalesce(try(cluster.harvester.vm_namespace, null), local.defaults.harvester.vm_namespace)
        image_name                   = cluster.harvester.image_name
        network_name                 = cluster.harvester.network_name
        cloud_credential_secret_name = cluster.harvester.cloud_credential_secret_name
        ssh_user                     = coalesce(try(cluster.harvester.ssh_user, null), local.defaults.harvester.ssh_user)
        user_data                    = coalesce(try(cluster.harvester.user_data, null), local.defaults.harvester.user_data)
        network_data                 = coalesce(try(cluster.harvester.network_data, null), local.defaults.harvester.network_data)
      }
      rke2 = {
        version                      = startswith(tostring(cluster.rke2.version), "v") ? tostring(cluster.rke2.version) : "v${cluster.rke2.version}"
        cni                          = coalesce(try(cluster.rke2.cni, null), local.defaults.rke2.cni)
        disable_kube_proxy           = coalesce(try(cluster.rke2.disable_kube_proxy, null), local.defaults.rke2.disable_kube_proxy)
        etcd_expose_metrics          = coalesce(try(cluster.rke2.etcd_expose_metrics, null), local.defaults.rke2.etcd_expose_metrics)
        resolv_conf                  = coalesce(try(cluster.rke2.resolv_conf, null), local.defaults.rke2.resolv_conf)
        kube_controller_manager_args = coalesce(try(cluster.rke2.kube_controller_manager_args, null), local.defaults.rke2.kube_controller_manager_args)
        kube_scheduler_args          = coalesce(try(cluster.rke2.kube_scheduler_args, null), local.defaults.rke2.kube_scheduler_args)
        kube_proxy_args              = coalesce(try(cluster.rke2.kube_proxy_args, null), local.defaults.rke2.kube_proxy_args)
        coredns = {
          local_zone        = coalesce(try(cluster.rke2.coredns.local_zone, null), local.defaults.rke2.coredns.local_zone)
          local_dns_server  = coalesce(try(cluster.rke2.coredns.local_dns_server, null), local.defaults.rke2.coredns.local_dns_server)
          cluster_domain    = coalesce(try(cluster.rke2.coredns.cluster_domain, null), local.defaults.rke2.coredns.cluster_domain)
          upstream_resolver = coalesce(try(cluster.rke2.coredns.upstream_resolver, null), local.defaults.rke2.coredns.upstream_resolver)
        }
        machine_pools = try(cluster.rke2.machine_pools, [])
      }
    }
    if try(cluster.enabled, true)
  }

  cluster_machine_pools = merge(
    {},
    [
      for cluster_name, cluster in local.clusters : {
        for pool in cluster.rke2.machine_pools : "${cluster_name}/${pool.name}" => {
          cluster_name = cluster_name
          cluster      = cluster
          pool_name    = pool.name
          machine_config_name = trimsuffix(
            substr("${cluster_name}-${pool.name}", 0, 63),
            "-"
          )
          quantity    = try(pool.quantity, 1)
          cpu_count   = tostring(try(pool.cpu, 4))
          memory_size = tostring(try(pool.memory_gi, 8))
          disk_size   = try(pool.disk_gi, 40)
          roles = {
            etcd          = try(pool.roles.etcd, false)
            control_plane = try(pool.roles.control_plane, false)
            worker        = try(pool.roles.worker, false)
          }
        }
      }
    ]...
  )
}

resource "kubernetes_manifest" "harvester_machine_config" {
  for_each = local.cluster_machine_pools

  manifest = {
    apiVersion = "rke-machine-config.cattle.io/v1"
    kind       = "HarvesterConfig"
    metadata = {
      name      = each.value.machine_config_name
      namespace = each.value.cluster.namespace
      labels = {
        cluster                           = each.value.cluster_name
        environment                       = each.value.cluster.environment
        platform                          = each.value.cluster.platform
        "${local.contract_prefix}/family" = each.value.cluster.family
      }
    }
    vmNamespace        = each.value.cluster.harvester.vm_namespace
    cpuCount           = each.value.cpu_count
    memorySize         = each.value.memory_size
    reservedMemorySize = "-1"
    diskInfo = jsonencode({
      disks = [
        {
          imageName = each.value.cluster.harvester.image_name
          size      = each.value.disk_size
          bootOrder = 1
        }
      ]
    })
    networkInfo = jsonencode({
      interfaces = [
        {
          networkName = each.value.cluster.harvester.network_name
        }
      ]
    })
    sshUser     = each.value.cluster.harvester.ssh_user
    userData    = each.value.cluster.harvester.user_data
    networkData = each.value.cluster.harvester.network_data
  }
}

resource "rancher2_cluster_v2" "harvester_rke2" {
  for_each = local.clusters

  depends_on = [kubernetes_manifest.harvester_machine_config]

  name               = each.value.name
  fleet_namespace    = each.value.namespace
  kubernetes_version = each.value.rke2.version

  annotations = {
    "${local.contract_prefix}/base-domain"                           = each.value.base_domain
    "${local.contract_prefix}/k8s-domain"                            = each.value.k8s_domain
    "${local.contract_prefix}/argo-domain"                           = each.value.argo_domain
    "${local.contract_prefix}/apps-path"                             = each.value.apps_path
    "${local.contract_prefix}/apps-repo-url"                         = each.value.apps_repo_url
    "${local.contract_prefix}/apps-target-revision"                  = each.value.apps_revision
    "${local.contract_prefix}/cert-email"                            = each.value.cert_email
    "${local.contract_prefix}/ingress-class"                         = each.value.ingress_class
    "${local.contract_prefix}/cluster-issuer"                        = each.value.cluster_issuer
    "${local.contract_prefix}/metallb-addresses"                     = jsonencode(each.value.metallb_addresses)
    "${local.contract_prefix}/observability-storage-class"           = each.value.observability.storage_class
    "${local.contract_prefix}/observability-object-storage-endpoint" = each.value.observability.object_storage.endpoint
    "${local.contract_prefix}/observability-object-storage-region"   = each.value.observability.object_storage.region
    "${local.contract_prefix}/observability-object-storage-insecure" = tostring(each.value.observability.object_storage.insecure)
  }

  labels = {
    cluster                                  = each.value.name
    environment                              = each.value.environment
    platform                                 = each.value.platform
    "${local.contract_prefix}/family"        = each.value.family
    "${local.contract_prefix}/observability" = each.value.observability.enabled ? "enabled" : "disabled"
  }

  local_auth_endpoint {}

  rke_config {
    chart_values = yamlencode({
      "rke2-coredns" = {
        servers = [
          {
            zones = [{ zone = each.value.rke2.coredns.local_zone }]
            port  = 53
            plugins = [
              { name = "errors" },
              { name = "cache", parameters = 30 },
              { name = "forward", parameters = ". ${each.value.rke2.coredns.local_dns_server}" },
            ]
          },
          {
            zones = [{ zone = "." }]
            port  = 53
            plugins = [
              { name = "errors" },
              { name = "health", configBlock = "lameduck 5s" },
              { name = "ready" },
              {
                name        = "kubernetes"
                parameters  = "${each.value.rke2.coredns.cluster_domain} in-addr.arpa ip6.arpa"
                configBlock = "pods insecure\nfallthrough in-addr.arpa ip6.arpa\nttl 30"
              },
              { name = "prometheus", parameters = "0.0.0.0:9153" },
              { name = "forward", parameters = ". ${each.value.rke2.coredns.upstream_resolver}" },
              { name = "cache", parameters = 30 },
              { name = "loop" },
              { name = "reload" },
              { name = "loadbalance" },
            ]
          }
        ]
      }
    })

    machine_global_config = yamlencode(merge(
      {
        cni                   = each.value.rke2.cni
        "cluster-domain"      = each.value.rke2.coredns.cluster_domain
        "disable-kube-proxy"  = each.value.rke2.disable_kube_proxy
        "etcd-expose-metrics" = each.value.rke2.etcd_expose_metrics
        "resolv-conf"         = each.value.rke2.resolv_conf
      },
      length(each.value.rke2.kube_controller_manager_args) > 0 ? {
        "kube-controller-manager-arg" = each.value.rke2.kube_controller_manager_args
      } : {},
      length(each.value.rke2.kube_scheduler_args) > 0 ? {
        "kube-scheduler-arg" = each.value.rke2.kube_scheduler_args
      } : {},
      length(each.value.rke2.kube_proxy_args) > 0 ? {
        "kube-proxy-arg" = each.value.rke2.kube_proxy_args
      } : {}
    ))

    dynamic "machine_pools" {
      for_each = {
        for key, pool in local.cluster_machine_pools : key => pool
        if pool.cluster_name == each.key
      }

      content {
        name                         = machine_pools.value.pool_name
        cloud_credential_secret_name = machine_pools.value.cluster.harvester.cloud_credential_secret_name
        control_plane_role           = machine_pools.value.roles.control_plane
        etcd_role                    = machine_pools.value.roles.etcd
        worker_role                  = machine_pools.value.roles.worker
        quantity                     = machine_pools.value.quantity

        machine_config {
          api_version = "rke-machine-config.cattle.io/v1"
          kind        = "HarvesterConfig"
          name        = machine_pools.value.machine_config_name
        }
      }
    }
  }
}
