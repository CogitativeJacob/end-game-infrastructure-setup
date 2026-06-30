terraform {
  required_version = ">= 1.10.0"

  required_providers {
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.35"
    }

    rancher2 = {
      source  = "rancher/rancher2"
      version = "~> 13.0"
    }
  }
}
