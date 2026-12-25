# Phase 5 — Kubernetes Storage Management

A self-contained storage lab on a **new, dedicated k3d cluster** named `storage-lab`. It does not use or modify an existing cluster. The scripts refuse to operate unless the current context is exactly `k3d-storage-lab`.

## What you will learn

- Container ephemeral storage with `emptyDir`
- PersistentVolumes (PV) and PersistentVolumeClaims (PVC)
- Static provisioning and claim-to-volume binding
- StorageClasses and dynamic provisioning
- Persistence across Pod replacement
- Access modes, volume modes and reclaim policies
- CSI architecture and how to inspect installed CSI components
- Storage troubleshooting and interview scenarios

## Architecture

```mermaid
flowchart TB
  U[Workload Pod] --> M[Volume mount]
  M --> C[PVC]
  C -->|binds to| P[PV]
  P --> S[Storage backend]
  SC[StorageClass] -->|dynamic provisioning request| P
  CSI[CSI controller and node plugins] -. provision / attach / mount .-> S
```

The dynamic provisioning exercise uses the k3s `local-path` StorageClass. This is a simple node-local provisioner, **not a CSI driver**. It is useful for learning PVC workflows but is not shared storage, highly available storage, or a production storage design.

## Prerequisites

- Linux, macOS, or WSL2 shell
- Docker running
- `kubectl`, `k3d`, and `helm` (Helm is optional for this lab)
- Bash

Check versions and Docker access:

```bash
docker info
kubectl version --client
k3d version
```

## Quick start

From the repository root:

```bash
chmod +x storage/kubernetes-storage/scripts/*.sh
./storage/kubernetes-storage/scripts/00-preflight.sh
./storage/kubernetes-storage/scripts/01-create-cluster.sh
./storage/kubernetes-storage/scripts/02-deploy-lab.sh
./storage/kubernetes-storage/scripts/03-verify.sh
```

The cluster creation script stops if a cluster named `storage-lab` already exists. It does not reuse, overwrite, or delete it. Inspect the script before running it.

## Exercises

1. Deploy an `emptyDir` Pod and observe that its data is tied to the Pod lifecycle.
2. Apply the static PV/PVC pair and inspect binding.
3. Create a dynamic PVC using `local-path`.
4. Deploy the persistence workload. Read `/data/marker.txt`, delete the Pod, wait for its replacement, and read the marker again.
5. Inspect StorageClasses, PVs, PVCs, CSI drivers and VolumeAttachments.

```bash
kubectl --context k3d-storage-lab -n storage-lab get pods,pvc
kubectl --context k3d-storage-lab get pv,storageclass,csidriver,volumeattachment
kubectl --context k3d-storage-lab -n storage-lab exec deploy/storage-writer -- cat /data/marker.txt
kubectl --context k3d-storage-lab -n storage-lab delete pod -l app=storage-writer
```

## Persistence architecture and lifecycle

```mermaid
stateDiagram-v2
  [*] --> Pending: PVC created
  Pending --> Bound: matching PV / provisioner succeeds
  Bound --> Mounted: Pod scheduled and volume mounted
  Mounted --> Bound: Pod removed, claim remains
  Bound --> Released: PVC deleted with Retain PV
  Released --> Available: administrator recovers and clears volume
```

## Important concepts

- **PV** is a cluster resource representing provisioned storage.
- **PVC** is a namespaced request for storage; Pods consume claims.
- **StorageClass** describes a class of storage and its provisioner.
- **Dynamic provisioning** creates storage in response to a PVC.
- **Static provisioning** uses a pre-created PV.
- **Reclaim policy** controls what happens to the backing asset after claim release. `Retain` preserves it for manual recovery; `Delete` asks the provisioner to remove it. `Recycle` is deprecated/unsupported in modern Kubernetes.
- **Volume mode** is `Filesystem` by default; `Block` exposes a raw block device where supported.
- **Snapshots** require a compatible CSI driver and snapshot controller/CRDs.
- **StatefulSets** provide stable identities and per-replica claims through `volumeClaimTemplates`.

## Access modes

| Mode | Meaning |
|---|---|
| RWO | ReadWriteOnce: read-write mount by one node; multiple Pods on that same node may still use it, depending on the driver. |
| ROX | ReadOnlyMany: read-only mounts by many nodes, if backend supports it. |
| RWX | ReadWriteMany: read-write mounts by many nodes, if backend supports it. |
| RWOP | ReadWriteOncePod: read-write mount by a single Pod; requires CSI support and compatible Kubernetes/CSI versions. |

Access modes are matching and mount capabilities, not a universal guarantee that every backend supports every mode. The lab's `local-path` example uses RWO. Do not change it to RWX/ROX and assume it will work.

## CSI inspection

```bash
kubectl --context k3d-storage-lab get csidrivers
kubectl --context k3d-storage-lab get pods -A | grep -i csi
kubectl --context k3d-storage-lab get volumeattachments
```

CSI consists of a controller-side component (provisioning, attach/detach, snapshots where implemented) and node-side components (stage/publish and mount operations). A `CSIDriver` object advertises a CSI driver to Kubernetes. The presence of a StorageClass alone does not prove that its provisioner is CSI.

## Cleanup

To delete only the dedicated lab cluster:

```bash
./storage/kubernetes-storage/scripts/99-cleanup.sh
```

The script requires the current context to be `k3d-storage-lab` and the exact typed confirmation `storage-lab`. It never deletes other clusters.

## Limitations and production notes

- The static PV uses `hostPath` inside the k3d node container. It is for demonstration only; it is not a production storage backend.
- The local-path provisioner is node-local and does not provide multi-node shared access or high availability.
- Production choices depend on durability, availability, performance, backup/restore, encryption, topology, access mode and operational requirements.
- Always verify the storage driver's documentation and supported access modes, expansion, snapshots and reclaim behavior.
