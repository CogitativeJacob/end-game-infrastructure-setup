import json
import os
import re
import sys
from pathlib import Path


DNS_LABEL_RE = re.compile(r"^[a-z0-9]([-a-z0-9]*[a-z0-9])?$")
RESOURCE_RE = re.compile(r"^[1-9][0-9]*(Mi|Gi)$")
IMAGE_ID_RE = re.compile(r"^[A-Za-z0-9][A-Za-z0-9._/-]*$")

DEFAULT_SSH_AUTHORIZED_KEY = "ssh-ed25519 REPLACE_WITH_PUBLIC_KEY user@example.com"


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


def validate_dns_label(name, value):
    if not DNS_LABEL_RE.fullmatch(value):
        raise ValueError(
            f"{name} must be a lowercase DNS label using a-z, 0-9, and hyphens"
        )


def validate_single_line(name, value):
    if "\n" in value or "\r" in value:
        raise ValueError(f"{name} must be a single-line value")


def validate_resource(name, value):
    if not RESOURCE_RE.fullmatch(value):
        raise ValueError(f"{name} must look like 2048Mi, 4Gi, or 20Gi")


def validate_positive_int(name, value):
    try:
        parsed = int(value)
    except ValueError as exc:
        raise ValueError(f"{name} must be a positive integer") from exc
    if parsed < 1:
        raise ValueError(f"{name} must be a positive integer")
    return parsed


def cloud_init_user_data(name, dns_server, ssh_authorized_key):
    return f"""#cloud-config
hostname: {name}
manage_etc_hosts: true
disable_root: true
ssh_pwauth: false
users:
  - default
  - name: platform
    groups:
      - adm
      - sudo
    sudo: ALL=(ALL) NOPASSWD:ALL
    shell: /bin/bash
    lock_passwd: true
    ssh_authorized_keys:
      - {yaml_string(ssh_authorized_key)}
package_update: true
packages:
  - qemu-guest-agent
bootcmd:
  - [mkdir, -p, /etc/systemd/resolved.conf.d]
write_files:
  - path: /etc/systemd/resolved.conf.d/dns.conf
    permissions: "0644"
    content: |
      [Resolve]
      DNS={dns_server}
      Domains=~.
      FallbackDNS=
runcmd:
  - [systemctl, daemon-reload]
  - [systemctl, restart, systemd-resolved]
  - [systemctl, enable, --now, qemu-guest-agent]"""


def network_data():
    return """network:
  version: 2
  ethernets:
    enp1s0:
      dhcp4: true
      dhcp6: false
      dhcp-identifier: mac"""


def indent_block(value, spaces):
    prefix = " " * spaces
    return "\n".join(f"{prefix}{line}" if line else prefix for line in value.splitlines())


def set_github_output(name, value):
    output_path = os.environ.get("GITHUB_OUTPUT", "").strip()
    if not output_path:
        return
    with open(output_path, "a", encoding="utf-8") as handle:
        handle.write(f"{name}={value}\n")


def main():
    name = required_env("VM_NAME")
    namespace = env_or_default("VM_NAMESPACE", "default")
    cpu_cores = validate_positive_int("CPU_CORES", env_or_default("CPU_CORES", "2"))
    cpu_sockets = validate_positive_int("CPU_SOCKETS", env_or_default("CPU_SOCKETS", "1"))
    cpu_threads = validate_positive_int("CPU_THREADS", env_or_default("CPU_THREADS", "1"))
    memory = env_or_default("MEMORY", "3996Mi")
    request_memory = env_or_default("REQUEST_MEMORY", "4Gi")
    root_disk_size = env_or_default("ROOT_DISK_SIZE", "20Gi")
    image_id = env_or_default("HARVESTER_IMAGE_ID", "default/image-example")
    image_name = env_or_default("HARVESTER_IMAGE_NAME", "ubuntu-24-04")
    network_attachment = env_or_default("NETWORK_ATTACHMENT_NAME", "main")
    network_type = env_or_default("NETWORK_TYPE", "multus")
    network_name = env_or_default("NETWORK_NAME", "default/main")
    dns_server = env_or_default("DNS_SERVER", "192.0.2.53")
    ssh_authorized_key = env_or_default("SSH_AUTHORIZED_KEY", DEFAULT_SSH_AUTHORIZED_KEY)

    validate_dns_label("VM_NAME", name)
    validate_dns_label("VM_NAMESPACE", namespace)
    for env_name, value in {
        "HARVESTER_IMAGE_ID": image_id,
        "HARVESTER_IMAGE_NAME": image_name,
        "NETWORK_ATTACHMENT_NAME": network_attachment,
        "NETWORK_TYPE": network_type,
        "NETWORK_NAME": network_name,
        "DNS_SERVER": dns_server,
        "SSH_AUTHORIZED_KEY": ssh_authorized_key,
    }.items():
        validate_single_line(env_name, value)
    for env_name, value in {
        "HARVESTER_IMAGE_ID": image_id,
        "HARVESTER_IMAGE_NAME": image_name,
        "NETWORK_ATTACHMENT_NAME": network_attachment,
        "NETWORK_NAME": network_name,
    }.items():
        if not IMAGE_ID_RE.fullmatch(value):
            raise ValueError(f"{env_name} contains unsupported characters")
    if network_type not in {"pod", "multus"}:
        raise ValueError("NETWORK_TYPE must be one of: pod, multus")
    validate_resource("MEMORY", memory)
    validate_resource("REQUEST_MEMORY", request_memory)
    validate_resource("ROOT_DISK_SIZE", root_disk_size)

    network_yaml = f"""network:
    attachmentName: {yaml_string(network_attachment)}
    type: {yaml_string(network_type)}"""
    if network_type == "multus":
        network_yaml = f"""{network_yaml}
    networkName: {yaml_string(network_name)}"""

    manifest = f"""# Generated by .github/workflows/create-harvester-vm.yml from Port self-service input.
vm:
  name: {yaml_string(name)}
  namespace: {yaml_string(namespace)}
  enabled: true
  type: cloudInit
  cpu:
    cores: {cpu_cores}
    sockets: {cpu_sockets}
    threads: {cpu_threads}
  memory: {yaml_string(memory)}
  requestMemory: {yaml_string(request_memory)}
  rootDisk:
    size: {yaml_string(root_disk_size)}
    imageId: {yaml_string(image_id)}
    imageName: {yaml_string(image_name)}
  {network_yaml}
  cloudInit:
    secretName: {yaml_string(name)}
    userData: |
{indent_block(cloud_init_user_data(name, dns_server, ssh_authorized_key), 6)}
    networkData: |
{indent_block(network_data(), 6)}
"""

    output_dir = Path(
        os.environ.get(
            "OUTPUT_DIR", "kubernetes/fleet-bundles/harvester-vms/port-vms"
        )
    )
    output_dir.mkdir(parents=True, exist_ok=True)
    output_path = output_dir / f"{name}.yaml"
    if output_path.exists():
        raise FileExistsError(f"{output_path} already exists; refusing to overwrite it")

    output_path.write_text(manifest, encoding="utf-8")
    print(f"Rendered {output_path}")
    set_github_output("output_path", output_path.as_posix())


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print(f"error: {exc}", file=sys.stderr)
        sys.exit(1)
