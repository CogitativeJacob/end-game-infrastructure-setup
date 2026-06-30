# Harvester VM Vending

This mirrors the private bundle shape:

- shared defaults live in `values.yaml`
- Port-generated requests live as one file per VM under `port-vms/*.yaml`
- the chart merges both sources at render time
- cloud-init VMs get a Secret with `userdata` and `networkdata`
- VM disks are backed by Harvester/Longhorn PVCs instead of container disks
- ISO and cloud-init boot modes are both supported

Fleet reconciles this bundle on the management cluster where Harvester/KubeVirt CRDs are available.
