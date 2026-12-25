# Access modes and volume semantics

| Mode | Access intent | Important caveat |
|---|---|---|
| ReadWriteOnce (RWO) | Read-write from one node | Does not necessarily mean one Pod; multiple Pods on that node may mount it. |
| ReadOnlyMany (ROX) | Read-only from many nodes | Backend and driver must support it. |
| ReadWriteMany (RWX) | Read-write from many nodes | Commonly needs a network/shared filesystem or suitable distributed backend. |
| ReadWriteOncePod (RWOP) | Read-write from one Pod | CSI-only capability with version/driver requirements. |

- `Filesystem` is the default volume mode; `Block` exposes a raw block device.
- PVC access modes participate in PV matching and mount behavior. They do not magically add backend capabilities.
- Storage topology and binding mode matter. `WaitForFirstConsumer` delays provisioning/binding until a consuming Pod is scheduled, helping topology-aware storage.
- Expansion requires a StorageClass with `allowVolumeExpansion: true` and a supporting driver/filesystem.
