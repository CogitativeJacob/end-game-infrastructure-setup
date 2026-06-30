#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${ROOT_DIR}"

terraform fmt -check -recursive terraform

if command -v helm >/dev/null 2>&1; then
  helm lint kubernetes/helm/management
  helm template management kubernetes/helm/management >/tmp/end-game-management.yaml
  helm lint kubernetes/fleet-bundles/harvester-rke2/baseline
  helm template baseline kubernetes/fleet-bundles/harvester-rke2/baseline >/tmp/end-game-baseline.yaml
  helm lint kubernetes/fleet-bundles/harvester-rke2/platform/cert-manager-config
  helm template cert-manager-config kubernetes/fleet-bundles/harvester-rke2/platform/cert-manager-config >/tmp/end-game-cert-manager-config.yaml
  helm lint kubernetes/fleet-bundles/harvester-rke2/platform/metallb-config
  helm template metallb-config kubernetes/fleet-bundles/harvester-rke2/platform/metallb-config >/tmp/end-game-metallb-config.yaml
  helm lint kubernetes/fleet-bundles/harvester-rke2/platform/coredns-config
  helm template coredns-config kubernetes/fleet-bundles/harvester-rke2/platform/coredns-config >/tmp/end-game-coredns-config.yaml
  helm lint kubernetes/fleet-bundles/harvester-rke2/argocd-apps
  helm template argocd-apps kubernetes/fleet-bundles/harvester-rke2/argocd-apps >/tmp/end-game-argocd-apps.yaml
  helm lint kubernetes/fleet-bundles/harvester-rke2/observability
  helm template observability kubernetes/fleet-bundles/harvester-rke2/observability >/tmp/end-game-observability.yaml
  helm lint kubernetes/fleet-bundles/harvester-vms
  helm template harvester-vms kubernetes/fleet-bundles/harvester-vms >/tmp/end-game-harvester-vms.yaml
else
  echo "helm not found; skipping Helm lint/template checks"
fi

if command -v yq >/dev/null 2>&1; then
  yq '.' terraform/rancher/environments/lab/clusters/example-rke2.yaml >/dev/null
else
  echo "yq not found; skipping YAML parse check"
fi

if rg -n "ungabunga|cogitativejacob|BEGIN .*PRIVATE|ghp_|xoxb-|token-[A-Za-z0-9]+:|onmicrosoft|192\\.168\\.254|10\\.0\\.0\\." --glob '!scripts/verify.sh' .; then
  echo "Potential private value found. Review the matches above."
  exit 1
fi

echo "Static verification passed."
