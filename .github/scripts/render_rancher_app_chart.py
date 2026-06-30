import json
import os
import re
import sys
from pathlib import Path, PurePosixPath


DNS_LABEL_RE = re.compile(r"^[a-z0-9]([-a-z0-9]*[a-z0-9])?$")
SAFE_IDENTIFIER_RE = re.compile(r"^[A-Za-z0-9][A-Za-z0-9._:/+-]*$")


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


def validate_safe_identifier(name, value):
    if "\n" in value or "\r" in value:
        raise ValueError(f"{name} must be a single-line value")
    if not SAFE_IDENTIFIER_RE.fullmatch(value):
        raise ValueError(f"{name} contains unsupported characters")


def validate_apps_path(value):
    path = PurePosixPath(value)
    parts = path.parts
    if path.is_absolute():
        raise ValueError("APPS_PATH must be a repository-relative path")
    if any(part in {"", ".", ".."} for part in parts):
        raise ValueError("APPS_PATH must not contain path traversal segments")
    if len(parts) < 3 or parts[0] != "kubernetes" or parts[1] != "helm":
        raise ValueError("APPS_PATH must stay under kubernetes/helm")


def main():
    cluster_name = required_env("CLUSTER_NAME")
    environment = required_env("CLUSTER_ENVIRONMENT")
    apps_path = env_or_default("APPS_PATH", f"kubernetes/helm/{cluster_name}-apps")

    validate_dns_label("CLUSTER_NAME", cluster_name)
    validate_dns_label("CLUSTER_ENVIRONMENT", environment)
    validate_safe_identifier("APPS_PATH", apps_path)
    validate_apps_path(apps_path)

    chart_dir = Path(apps_path)
    chart_name = chart_dir.name
    chart_dir.mkdir(parents=True, exist_ok=True)

    chart_yaml_path = chart_dir / "Chart.yaml"
    values_yaml_path = chart_dir / "values.yaml"

    if chart_yaml_path.exists() or values_yaml_path.exists():
        raise FileExistsError(
            f"{apps_path} already contains Chart.yaml or values.yaml; refusing to overwrite it"
        )

    chart_yaml_path.write_text(
        "\n".join(
            [
                "apiVersion: v2",
                f"name: {chart_name}",
                f"description: Applications for the {cluster_name} cluster",
                "type: application",
                "version: 0.1.0",
                'appVersion: "1.0.0"',
                "",
            ]
        ),
        encoding="utf-8",
    )
    values_yaml_path.write_text(
        "\n".join(
            [
                f"environment: {yaml_string(environment)}",
                "",
            ]
        ),
        encoding="utf-8",
    )

    print(f"Rendered {chart_yaml_path}")
    print(f"Rendered {values_yaml_path}")


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print(f"error: {exc}", file=sys.stderr)
        sys.exit(1)
