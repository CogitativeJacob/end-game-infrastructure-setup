# Port-Generated Harvester VMs

Port self-service requests create one YAML file per VM in this directory.

The Helm chart loads `port-vms/*.yaml` with `.Files.Glob`, so each request can add an isolated VM definition without editing the shared `values.yaml` list.
