import json
import os
import re
import sys
from pathlib import Path, PurePosixPath
from urllib.parse import urlparse


DNS_LABEL_RE = re.compile(r"^[a-z0-9]([-a-z0-9]*[a-z0-9])?$")
SAFE_NAME_RE = re.compile(r"^[A-Za-z0-9][A-Za-z0-9._/-]*$")
SAFE_PROJECT_RE = re.compile(r"^[A-Za-z0-9][A-Za-z0-9._-]*$")
DOMAIN_RE = re.compile(r"^[a-z0-9]([a-z0-9.-]*[a-z0-9])?$")


def required_env(name):
    value = os.environ.get(name, "").strip()
    if not value:
        raise ValueError(f"{name} is required")
    return value


def validate_dns_label(name, value):
    if not DNS_LABEL_RE.fullmatch(value):
        raise ValueError(
            f"{name} must be a lowercase DNS label using a-z, 0-9, and hyphens"
        )


def validate_single_line(name, value):
    if "\n" in value or "\r" in value:
        raise ValueError(f"{name} must be a single-line value")


def env_or_default(name, default):
    value = os.environ.get(name)
    if value is None or not value.strip():
        return default
    return value.strip()


def yaml_string(value):
    return json.dumps(value)


def indent_block(value, spaces):
    prefix = " " * spaces
    return "\n".join(f"{prefix}{line}" if line else prefix for line in value.splitlines())


def validate_apps_path(name, value):
    validate_single_line(name, value)
    path = PurePosixPath(value)
    parts = path.parts
    if path.is_absolute():
        raise ValueError(f"{name} must be a repository-relative path")
    if any(part in {"", ".", ".."} for part in parts):
        raise ValueError(f"{name} must not contain path traversal segments")
    if len(parts) < 3 or parts[0] != "kubernetes" or parts[1] != "helm":
        raise ValueError(f"{name} must stay under kubernetes/helm")


def parse_top_level_yaml_scalars(path):
    values = {}
    for raw_line in path.read_text(encoding="utf-8").splitlines():
        stripped = raw_line.strip()
        if not stripped or stripped.startswith("#") or raw_line[0].isspace():
            continue
        key, separator, raw_value = raw_line.partition(":")
        if not separator:
            continue
        value = raw_value.strip()
        if value and value[0] == value[-1] and value[0] in {'"', "'"}:
            value = value[1:-1]
        values[key.strip()] = value
    return values


def load_cluster_defaults(cluster_name):
    cluster_path = Path(f"terraform/rancher/environments/lab/clusters/{cluster_name}.yaml")
    if not cluster_path.exists():
        raise FileNotFoundError(
            f"{cluster_path} does not exist; create the cluster catalog entry before adding cluster-scoped Argo applications"
        )

    values = parse_top_level_yaml_scalars(cluster_path)
    base_domain = values.get("base_domain", "")
    k8s_domain = values.get("k8s_domain", "")
    if not k8s_domain:
        if not base_domain:
            raise ValueError(f"{cluster_path} is missing base_domain")
        k8s_domain = f"{cluster_name}.k8s.{base_domain}"

    return {
        "apps_path": values.get("apps_path") or f"kubernetes/helm/{cluster_name}-apps",
        "ingress_domain": k8s_domain,
    }


def set_github_output(name, value):
    output_path = os.environ.get("GITHUB_OUTPUT", "").strip()
    if not output_path:
        return
    with open(output_path, "a", encoding="utf-8") as handle:
        handle.write(f"{name}={value}\n")


def standard_values(app_name, ingress_domain, ingress_class, cluster_issuer, storage_class):
    host = f"{app_name}.{ingress_domain}"
    return f"""ingress:
  enabled: true
  ingressClassName: {ingress_class}
  className: {ingress_class}
  pathType: ImplementationSpecific
  annotations:
    cert-manager.io/cluster-issuer: {cluster_issuer}
    nginx.ingress.kubernetes.io/force-ssl-redirect: "true"
    nginx.ingress.kubernetes.io/ssl-passthrough: "false"
    nginx.ingress.kubernetes.io/proxy-body-size: "100m"
  hosts:
    - host: {host}
      paths:
        - /
  tls:
    - secretName: {app_name}-tls
      hosts:
        - {host}
persistence:
  enabled: true
  size: 10Gi
  storageClass: {storage_class}"""


def main():
    app_name = required_env("APP_NAME")
    cluster_name = required_env("CLUSTER_NAME")
    chart = required_env("CHART")
    repo_url = required_env("REPO_URL")
    target_revision = required_env("TARGET_REVISION")
    namespace = required_env("DESTINATION_NAMESPACE")
    project = required_env("ARGOCD_PROJECT")
    cluster_defaults = load_cluster_defaults(cluster_name)
    apps_path = env_or_default("APPS_PATH", cluster_defaults["apps_path"])
    ingress_domain = env_or_default("INGRESS_DOMAIN", cluster_defaults["ingress_domain"])
    destination_server = env_or_default("DESTINATION_SERVER", "https://kubernetes.default.svc")
    ingress_class = env_or_default("INGRESS_CLASS", "nginx")
    cluster_issuer = env_or_default("CLUSTER_ISSUER", "vault-acme")
    storage_class = env_or_default("STORAGE_CLASS", "longhorn")
    values_block = os.environ.get("VALUES_BLOCK", "").strip()

    validate_dns_label("APP_NAME", app_name)
    validate_dns_label("CLUSTER_NAME", cluster_name)
    validate_dns_label("DESTINATION_NAMESPACE", namespace)
    validate_apps_path("APPS_PATH", apps_path)

    for env_name, value in {
        "CHART": chart,
        "REPO_URL": repo_url,
        "TARGET_REVISION": target_revision,
        "ARGOCD_PROJECT": project,
        "INGRESS_DOMAIN": ingress_domain,
        "DESTINATION_SERVER": destination_server,
        "INGRESS_CLASS": ingress_class,
        "CLUSTER_ISSUER": cluster_issuer,
        "STORAGE_CLASS": storage_class,
    }.items():
        validate_single_line(env_name, value)

    if not SAFE_NAME_RE.fullmatch(chart):
        raise ValueError("CHART contains unsupported characters")
    if not SAFE_PROJECT_RE.fullmatch(project):
        raise ValueError("ARGOCD_PROJECT contains unsupported characters")
    if not ingress_domain or not DOMAIN_RE.fullmatch(ingress_domain):
        raise ValueError("INGRESS_DOMAIN must be a DNS domain")
    destination_parts = urlparse(destination_server)
    if destination_parts.scheme not in {"http", "https"} or not destination_parts.netloc:
        raise ValueError("DESTINATION_SERVER must be a valid http or https URL")

    rendered_values = standard_values(
        app_name=app_name,
        ingress_domain=ingress_domain,
        ingress_class=ingress_class,
        cluster_issuer=cluster_issuer,
        storage_class=storage_class,
    )
    if values_block:
        rendered_values = f"{rendered_values}\n\n# Port-provided chart values.\n{values_block}"

    manifest = f"""# Generated by .github/workflows/create-argo-application.yml from Port self-service input.
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: {yaml_string(app_name)}
  namespace: argocd
  annotations:
    argocd.argoproj.io/sync-wave: "5"
  finalizers:
    - resources-finalizer.argocd.argoproj.io
spec:
  project: {yaml_string(project)}
  destination:
    namespace: {yaml_string(namespace)}
    server: {yaml_string(destination_server)}
  source:
    repoURL: {yaml_string(repo_url)}
    chart: {yaml_string(chart)}
    targetRevision: {yaml_string(target_revision)}
    helm:
      releaseName: {yaml_string(app_name)}
      values: |
{indent_block(rendered_values, 8)}
  syncPolicy:
    automated:
      prune: true
      selfHeal: true
    syncOptions:
      - CreateNamespace=true
      - ServerSideApply=true
"""

    chart_dir = Path(apps_path)
    chart_yaml_path = chart_dir / "Chart.yaml"
    if not chart_yaml_path.exists():
        raise FileNotFoundError(
            f"{chart_yaml_path} does not exist; scaffold the cluster apps chart before adding applications"
        )

    output_dir = Path(os.environ.get("OUTPUT_DIR", f"{apps_path}/templates"))
    output_dir.mkdir(parents=True, exist_ok=True)
    output_path = output_dir / f"{app_name}.yaml"
    if output_path.exists():
        raise FileExistsError(f"{output_path} already exists; refusing to overwrite it")

    output_path.write_text(manifest, encoding="utf-8")
    print(f"Rendered {output_path}")
    set_github_output("output_path", output_path.as_posix())
    set_github_output("apps_path", apps_path)
    set_github_output("ingress_domain", ingress_domain)
    set_github_output("cluster_name", cluster_name)


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print(f"error: {exc}", file=sys.stderr)
        sys.exit(1)
