variable "rancher_api_url" {
  description = "Rancher API URL."
  type        = string
}

variable "rancher_token_key" {
  description = "Full Rancher API token key. Prefer this over split access/secret values."
  type        = string
  sensitive   = true
  default     = null
}

variable "rancher_access_key" {
  description = "Rancher API access key. Only set this when not using rancher_token_key."
  type        = string
  sensitive   = true
  default     = null
}

variable "rancher_secret_key" {
  description = "Rancher API secret key. Only set this when not using rancher_token_key."
  type        = string
  sensitive   = true
  default     = null
}

variable "rancher_insecure" {
  description = "Set true only for lab Rancher endpoints using private or self-signed certificates."
  type        = bool
  default     = false
}

variable "kubeconfig_path" {
  description = "Kubeconfig path used to create Rancher machine config CRs on the management cluster."
  type        = string
  default     = "~/.kube/config"
}

variable "kube_context" {
  description = "Optional kubeconfig context for the Rancher local management cluster."
  type        = string
  default     = null
}

variable "cluster_defaults" {
  description = "Default Rancher, Harvester, RKE2, and Fleet contract values applied to every cluster."
  type = object({
    namespace = optional(string, "fleet-default")
    platform  = optional(string, "harvester")
    family    = optional(string, "rke2")

    harvester = optional(object({
      vm_namespace = optional(string, "default")
      ssh_user     = optional(string, "ubuntu")
      user_data    = optional(string)
      network_data = optional(string)
      }), {
      vm_namespace = "default"
      ssh_user     = "ubuntu"
      user_data    = null
      network_data = null
    })

    rke2 = optional(object({
      cni                          = optional(string, "canal")
      disable_kube_proxy           = optional(bool, false)
      etcd_expose_metrics          = optional(bool, true)
      resolv_conf                  = optional(string, "/run/systemd/resolve/resolv.conf")
      kube_controller_manager_args = optional(list(string), ["bind-address=0.0.0.0"])
      kube_scheduler_args          = optional(list(string), ["bind-address=0.0.0.0"])
      kube_proxy_args              = optional(list(string), ["metrics-bind-address=0.0.0.0:10249"])
      coredns = optional(object({
        local_zone        = optional(string, "example.com")
        local_dns_server  = optional(string, "192.0.2.53")
        cluster_domain    = optional(string, "cluster.local")
        upstream_resolver = optional(string, "/etc/resolv.conf")
        }), {
        local_zone        = "example.com"
        local_dns_server  = "192.0.2.53"
        cluster_domain    = "cluster.local"
        upstream_resolver = "/etc/resolv.conf"
      })
      }), {
      cni                          = "canal"
      disable_kube_proxy           = false
      etcd_expose_metrics          = true
      resolv_conf                  = "/run/systemd/resolve/resolv.conf"
      kube_controller_manager_args = ["bind-address=0.0.0.0"]
      kube_scheduler_args          = ["bind-address=0.0.0.0"]
      kube_proxy_args              = ["metrics-bind-address=0.0.0.0:10249"]
      coredns = {
        local_zone        = "example.com"
        local_dns_server  = "192.0.2.53"
        cluster_domain    = "cluster.local"
        upstream_resolver = "/etc/resolv.conf"
      }
    })

    ingress = optional(object({
      class_name     = optional(string, "nginx")
      cluster_issuer = optional(string, "vault-acme")
      }), {
      class_name     = "nginx"
      cluster_issuer = "vault-acme"
    })

    apps = optional(object({
      repo_url        = optional(string, "https://github.com/example/end-game-infrastructure-setup.git")
      target_revision = optional(string, "main")
      }), {
      repo_url        = "https://github.com/example/end-game-infrastructure-setup.git"
      target_revision = "main"
    })

    observability = optional(object({
      enabled       = optional(bool, false)
      storage_class = optional(string, "longhorn")
      object_storage = optional(object({
        endpoint = optional(string, "http://198.51.100.60:9000")
        region   = optional(string, "us-east-1")
        insecure = optional(bool, true)
        }), {
        endpoint = "http://198.51.100.60:9000"
        region   = "us-east-1"
        insecure = true
      })
      }), {
      enabled       = false
      storage_class = "longhorn"
      object_storage = {
        endpoint = "http://198.51.100.60:9000"
        region   = "us-east-1"
        insecure = true
      }
    })
  })
  default = {
    namespace = "fleet-default"
    platform  = "harvester"
    family    = "rke2"
    harvester = {
      vm_namespace = "default"
      ssh_user     = "ubuntu"
      user_data    = <<-EOT
        #cloud-config
        package_update: true
        packages:
          - qemu-guest-agent
          - iptables
        bootcmd:
          - [mkdir, -p, /etc/systemd/resolved.conf.d]
        write_files:
          - path: /etc/systemd/resolved.conf.d/dns.conf
            permissions: "0644"
            content: |
              [Resolve]
              DNS=192.0.2.53
              Domains=~.
              FallbackDNS=
        runcmd:
          - [systemctl, daemon-reload]
          - [systemctl, restart, systemd-resolved]
          - [systemctl, enable, --now, qemu-guest-agent.service]
      EOT
      network_data = <<-EOT
        network:
          version: 2
          ethernets:
            enp1s0:
              dhcp4: true
              dhcp6: false
              dhcp-identifier: mac
      EOT
    }
    rke2 = {
      cni                          = "canal"
      disable_kube_proxy           = false
      etcd_expose_metrics          = true
      resolv_conf                  = "/run/systemd/resolve/resolv.conf"
      kube_controller_manager_args = ["bind-address=0.0.0.0"]
      kube_scheduler_args          = ["bind-address=0.0.0.0"]
      kube_proxy_args              = ["metrics-bind-address=0.0.0.0:10249"]
      coredns = {
        local_zone        = "example.com"
        local_dns_server  = "192.0.2.53"
        cluster_domain    = "cluster.local"
        upstream_resolver = "/etc/resolv.conf"
      }
    }
    ingress = {
      class_name     = "nginx"
      cluster_issuer = "vault-acme"
    }
    apps = {
      repo_url        = "https://github.com/example/end-game-infrastructure-setup.git"
      target_revision = "main"
    }
    observability = {
      enabled       = false
      storage_class = "longhorn"
      object_storage = {
        endpoint = "http://198.51.100.60:9000"
        region   = "us-east-1"
        insecure = true
      }
    }
  }
}

variable "clusters" {
  description = "Optional Terraform-owned Rancher downstream cluster overrides keyed by cluster name. Tracked self-service clusters live in clusters/*.yaml."
  type = map(object({
    enabled     = optional(bool, true)
    namespace   = optional(string)
    environment = string
    platform    = optional(string)
    family      = optional(string)

    base_domain = string
    k8s_domain  = optional(string)
    argo_domain = optional(string)
    apps_path   = optional(string)

    apps = optional(object({
      repo_url        = optional(string)
      target_revision = optional(string)
    }), {})

    cert_manager = optional(object({
      email = optional(string)
    }), {})

    ingress = optional(object({
      class_name     = optional(string)
      cluster_issuer = optional(string)
    }), {})

    metallb = optional(object({
      addresses = optional(list(string), [])
    }), {})

    observability = optional(object({
      enabled       = optional(bool)
      storage_class = optional(string)
      object_storage = optional(object({
        endpoint = optional(string)
        region   = optional(string)
        insecure = optional(bool)
      }), {})
    }), {})

    harvester = object({
      vm_namespace                 = optional(string)
      image_name                   = string
      network_name                 = string
      cloud_credential_secret_name = string
      ssh_user                     = optional(string)
      user_data                    = optional(string)
      network_data                 = optional(string)
    })

    rke2 = object({
      version                      = string
      cni                          = optional(string)
      disable_kube_proxy           = optional(bool)
      etcd_expose_metrics          = optional(bool)
      resolv_conf                  = optional(string)
      kube_controller_manager_args = optional(list(string))
      kube_scheduler_args          = optional(list(string))
      kube_proxy_args              = optional(list(string))
      coredns = optional(object({
        local_zone        = optional(string)
        local_dns_server  = optional(string)
        cluster_domain    = optional(string)
        upstream_resolver = optional(string)
      }), {})
      machine_pools = list(object({
        name      = string
        quantity  = optional(number, 1)
        cpu       = optional(number, 4)
        memory_gi = optional(number, 8)
        disk_gi   = optional(number, 40)
        roles = optional(object({
          etcd          = optional(bool, false)
          control_plane = optional(bool, false)
          worker        = optional(bool, false)
          }), {
          etcd          = false
          control_plane = false
          worker        = true
        })
      }))
    })
  }))
  default = {}

  validation {
    condition = alltrue([
      for cluster_name, cluster in var.clusters : length(cluster.rke2.machine_pools) > 0
      if cluster.enabled
    ])
    error_message = "Each enabled cluster must include at least one RKE2 machine pool."
  }

  validation {
    condition = alltrue(flatten([
      for cluster_name, cluster in var.clusters : [
        for pool in cluster.rke2.machine_pools : pool.roles.etcd || pool.roles.control_plane || pool.roles.worker
      ]
      if cluster.enabled
    ]))
    error_message = "Every machine pool must enable at least one role: etcd, control_plane, or worker."
  }
}
