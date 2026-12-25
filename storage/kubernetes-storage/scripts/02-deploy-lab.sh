#!/usr/bin/env bash
set -euo pipefail
CTX="k3d-storage-lab"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
guard_context() {
  local current
  current="$(kubectl config current-context 2>/dev/null || true)"
  if [[ "$current" != "$CTX" ]]; then
    echo "ERROR: current context is '$current'; switch explicitly to '$CTX' before continuing." >&2
    exit 1
  fi
}
guard_context
kubectl --context "$CTX" get nodes
kubectl --context "$CTX" get storageclass local-path >/dev/null 2>&1 || {
  echo "ERROR: StorageClass 'local-path' is not installed. This lab expects the default k3s local-path provisioner." >&2
  exit 1
}
kubectl --context "$CTX" apply -f "$ROOT/manifests/00-namespace.yaml"
kubectl --context "$CTX" apply -f "$ROOT/manifests/10-emptydir.yaml"
kubectl --context "$CTX" apply -f "$ROOT/manifests/20-static-pv.yaml"
kubectl --context "$CTX" apply -f "$ROOT/manifests/21-static-pvc.yaml"
kubectl --context "$CTX" apply -f "$ROOT/manifests/30-dynamic-pvc.yaml"
kubectl --context "$CTX" apply -f "$ROOT/manifests/40-persistence-app.yaml"
kubectl --context "$CTX" -n storage-lab wait --for=condition=Ready pod -l app=emptydir-demo --timeout=180s
kubectl --context "$CTX" -n storage-lab wait --for=condition=Ready pod -l app=storage-writer --timeout=180s
echo "Lab resources applied."
