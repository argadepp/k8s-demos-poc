# Scripts

- `01-create-cluster-and-install.sh`: creates a new dedicated k3d cluster and installs Cilium/Hubble using Helm.
- `99-cleanup.sh`: interactively deletes only the dedicated `cilium-lab` cluster.

Override defaults with environment variables, for example:

```bash
CLUSTER_NAME=cilium-lab CILIUM_VERSION=1.20.5 ./scripts/01-create-cluster-and-install.sh
```

The setup script intentionally refuses to reuse an existing cluster name.
