import json
import os
import re
import sys
from pathlib import Path


DNS_LABEL_RE = re.compile(r"^[a-z0-9]([-a-z0-9]*[a-z0-9])?$")
DOMAIN_RE = re.compile(r"^[a-z0-9]([a-z0-9.-]*[a-z0-9])?$")
SAFE_IDENTIFIER_RE = re.compile(r"^[A-Za-z0-9][A-Za-z0-9._:/+-]*$")
ADDRESS_RE = re.compile(r"^[0-9a-fA-F:.]+(/[0-9]{1,3})?(-[0-9a-fA-F:.]+)?$")


def required_env(name):
    value = os.environ.get(name, "").strip()
    if not value:
        raise ValueError(f"{name} is required")
    return value


def env_or_default(name, default):
    value = os.environ.get(name)
    if value is None or not value.strip():
        return default
    return value.strip()


def yaml_string(value):
    return json.dumps(value)


def yaml_bool(value):
    return "true" if value else "false"


def parse_bool(name, value):
    normalized = value.strip().lower()
    if normalized in {"true", "1", "yes", "on"}:
        return True
    if normalized in {"false", "0", "no", "off"}:
        return False
    raise ValueError(f"{name} must be true or false")


def positive_int(name, value):
    try:
        parsed = int(value)
    except ValueError as exc:
        raise ValueError(f"{name} must be a positive integer") from exc
    if parsed < 1:
        raise ValueError(f"{name} must be a positive integer")
    return parsed


def validate_dns_label(name, value):
    if not DNS_LABEL_RE.fullmatch(value):
        raise ValueError(
            f"{name} must be a lowercase DNS label using a-z, 0-9, and hyphens"
        )


def validate_domain(name, value):
    if not DOMAIN_RE.fullmatch(value) or ".." in value:
        raise ValueError(f"{name} must be a DNS domain")


def validate_single_line(name, value):
    if "\n" in value or "\r" in value:
        raise ValueError(f"{name} must be a single-line value")


def validate_safe_identifier(name, value):
    validate_single_line(name, value)
    if not SAFE_IDENTIFIER_RE.fullmatch(value):
        raise ValueError(f"{name} contains unsupported characters")


def parse_addresses(value):
    addresses = [address.strip() for address in value.split(",") if address.strip()]
    if not addresses:
        raise ValueError("METALLB_ADDRESSES must include at least one range or CIDR")
    for address in addresses:
        validate_single_line("METALLB_ADDRESSES", address)
        if not ADDRESS_RE.fullmatch(address):
            raise ValueError(f"unsupported MetalLB address range: {address}")
    return addresses


def indent_items(items, spaces):
    prefix = " " * spaces
    return "\n".join(f"{prefix}- {yaml_string(item)}" for item in items)


def main():
    cluster_name = required_env("CLUSTER_NAME")
    namespace = env_or_default("FLEET_NAMESPACE", "fleet-default")
    environment = required_env("CLUSTER_ENVIRONMENT")
    base_domain = required_env("BASE_DOMAIN")
    apps_path = env_or_default("APPS_PATH", f"kubernetes/helm/{cluster_name}-apps")
    metallb_addresses = parse_addresses(required_env("METALLB_ADDRESSES"))
    observability_enabled = parse_bool(
        "ENABLE_OBSERVABILITY_STACK",
        env_or_default("ENABLE_OBSERVABILITY_STACK", "true"),
    )
    observability_storage_class = env_or_default("OBSERVABILITY_STORAGE_CLASS", "longhorn")
    observability_object_storage_endpoint = env_or_default(
        "OBSERVABILITY_OBJECT_STORAGE_ENDPOINT",
        "198.51.100.60:9000",
    )
    observability_object_storage_region = env_or_default(
        "OBSERVABILITY_OBJECT_STORAGE_REGION",
        "us-east-1",
    )
    observability_object_storage_insecure = parse_bool(
        "OBSERVABILITY_OBJECT_STORAGE_INSECURE",
        env_or_default("OBSERVABILITY_OBJECT_STORAGE_INSECURE", "true"),
    )

    harvester_vm_namespace = env_or_default("HARVESTER_VM_NAMESPACE", "default")
    harvester_image_name = required_env("HARVESTER_IMAGE_NAME")
    harvester_network_name = required_env("HARVESTER_NETWORK_NAME")
    harvester_cloud_credential = required_env("HARVESTER_CLOUD_CREDENTIAL_SECRET_NAME")
    harvester_ssh_user = env_or_default("HARVESTER_SSH_USER", "ubuntu")

    rke2_version = required_env("RKE2_VERSION")
    pool_name = env_or_default("MACHINE_POOL_NAME", "all-roles")
    pool_quantity = positive_int("MACHINE_POOL_QUANTITY", env_or_default("MACHINE_POOL_QUANTITY", "1"))
    pool_cpu = positive_int("MACHINE_POOL_CPU", env_or_default("MACHINE_POOL_CPU", "4"))
    pool_memory_gi = positive_int("MACHINE_POOL_MEMORY_GI", env_or_default("MACHINE_POOL_MEMORY_GI", "8"))
    pool_disk_gi = positive_int("MACHINE_POOL_DISK_GI", env_or_default("MACHINE_POOL_DISK_GI", "40"))
    role_etcd = parse_bool("MACHINE_POOL_ROLE_ETCD", env_or_default("MACHINE_POOL_ROLE_ETCD", "true"))
    role_control_plane = parse_bool(
        "MACHINE_POOL_ROLE_CONTROL_PLANE",
        env_or_default("MACHINE_POOL_ROLE_CONTROL_PLANE", "true"),
    )
    role_worker = parse_bool("MACHINE_POOL_ROLE_WORKER", env_or_default("MACHINE_POOL_ROLE_WORKER", "true"))

    for env_name, value in {
        "CLUSTER_NAME": cluster_name,
        "FLEET_NAMESPACE": namespace,
        "CLUSTER_ENVIRONMENT": environment,
        "HARVESTER_VM_NAMESPACE": harvester_vm_namespace,
        "MACHINE_POOL_NAME": pool_name,
    }.items():
        validate_dns_label(env_name, value)

    validate_domain("BASE_DOMAIN", base_domain)
    for env_name, value in {
        "APPS_PATH": apps_path,
        "HARVESTER_IMAGE_NAME": harvester_image_name,
        "HARVESTER_NETWORK_NAME": harvester_network_name,
        "HARVESTER_CLOUD_CREDENTIAL_SECRET_NAME": harvester_cloud_credential,
        "HARVESTER_SSH_USER": harvester_ssh_user,
        "OBSERVABILITY_STORAGE_CLASS": observability_storage_class,
        "OBSERVABILITY_OBJECT_STORAGE_ENDPOINT": observability_object_storage_endpoint,
        "OBSERVABILITY_OBJECT_STORAGE_REGION": observability_object_storage_region,
        "RKE2_VERSION": rke2_version,
    }.items():
        validate_safe_identifier(env_name, value)

    if not (role_etcd or role_control_plane or role_worker):
        raise ValueError("at least one machine pool role must be enabled")

    manifest = f"""# Generated by .github/workflows/create-rancher-cluster.yml from Port self-service input.
enabled: true
namespace: {yaml_string(namespace)}
environment: {yaml_string(environment)}
base_domain: {yaml_string(base_domain)}
apps_path: {yaml_string(apps_path)}
metallb:
  addresses:
{indent_items(metallb_addresses, 4)}
observability:
  enabled: {yaml_bool(observability_enabled)}
  storage_class: {yaml_string(observability_storage_class)}
  object_storage:
    endpoint: {yaml_string(observability_object_storage_endpoint)}
    region: {yaml_string(observability_object_storage_region)}
    insecure: {yaml_bool(observability_object_storage_insecure)}
harvester:
  vm_namespace: {yaml_string(harvester_vm_namespace)}
  image_name: {yaml_string(harvester_image_name)}
  network_name: {yaml_string(harvester_network_name)}
  cloud_credential_secret_name: {yaml_string(harvester_cloud_credential)}
  ssh_user: {yaml_string(harvester_ssh_user)}
rke2:
  version: {yaml_string(rke2_version)}
  machine_pools:
    - name: {yaml_string(pool_name)}
      quantity: {pool_quantity}
      cpu: {pool_cpu}
      memory_gi: {pool_memory_gi}
      disk_gi: {pool_disk_gi}
      roles:
        etcd: {yaml_bool(role_etcd)}
        control_plane: {yaml_bool(role_control_plane)}
        worker: {yaml_bool(role_worker)}
"""

    output_dir = Path(
        os.environ.get(
            "OUTPUT_DIR", "terraform/rancher/environments/lab/clusters"
        )
    )
    output_dir.mkdir(parents=True, exist_ok=True)
    output_path = output_dir / f"{cluster_name}.yaml"
    if output_path.exists():
        raise FileExistsError(f"{output_path} already exists; refusing to overwrite it")

    output_path.write_text(manifest, encoding="utf-8")
    print(f"Rendered {output_path}")


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print(f"error: {exc}", file=sys.stderr)
        sys.exit(1)
