# Troubleshooting

## PVC remains Pending

- Run `kubectl -n storage-lab describe pvc <claim>` and inspect Events.
- Check `kubectl get storageclass` and confirm the requested class exists.
- Check provisioner/controller Pods and their logs.
- Confirm requested access mode, capacity and topology are supported.
- For static binding, confirm PV capacity, class, access modes and selector match.

## Pod stuck in ContainerCreating

- Run `kubectl -n storage-lab describe pod <pod>`.
- Inspect Events for mount, attach, permission or image-pull errors.
- Check node health and provisioner/CSI node-plugin logs as applicable.

## No CSIDriver objects

- Identify the provisioner used by the StorageClass.
- The k3s local-path provisioner in this lab is not CSI; no CSIDriver object is expected for it.

## PV is Released after PVC deletion

- Inspect the PV reclaim policy.
- With Retain, the backing data is preserved and requires administrator recovery/rebinding steps.
- With Delete, a supporting provisioner may delete the backing asset.
- Do not manually remove storage data until its owner and recovery requirements are understood.

## Useful commands

```bash
kubectl get sc
kubectl get pv
kubectl -n storage-lab get pvc
kubectl -n storage-lab describe pvc dynamic-demo-pvc
kubectl -n storage-lab describe pod -l app=storage-writer
kubectl get csidrivers
kubectl get volumeattachments
```
