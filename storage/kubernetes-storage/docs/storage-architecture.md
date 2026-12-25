# Storage architecture notes

## Request and provisioning flow

1. A user creates a PVC in a namespace.
2. Kubernetes matches it with an available PV, or asks the PVC's StorageClass provisioner to create one.
3. The PVC and PV bind.
4. A Pod references the PVC. The scheduler and volume subsystem coordinate topology and mount operations.
5. The kubelet and volume plugin make the volume available inside the container.

## CSI components

- **Controller service:** CreateVolume, DeleteVolume, ControllerPublishVolume, ControllerUnpublishVolume and optional snapshot/expansion operations.
- **Node service:** NodeStageVolume, NodePublishVolume and corresponding unstage/unpublish operations.
- **CSI driver registration:** A CSIDriver object advertises driver behavior to Kubernetes.
- **External sidecars:** Common deployments use provisioner, attacher, resizer and snapshotter sidecars where those features are implemented.

Not every CSI driver supports every optional operation. Check its compatibility matrix.

## Local-path versus CSI

The k3s local-path provisioner creates node-local directories and provisions PVs. It is not a CSI driver; an empty CSIDriver inventory is therefore not, by itself, a lab failure.
