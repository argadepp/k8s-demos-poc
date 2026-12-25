#!/usr/bin/env bash
set -euo pipefail
CTX="k3d-storage-lab"
current="$(kubectl config current-context 2>/dev/null || true)"
[[ "$current" == "$CTX" ]] || { echo "ERROR: current context must be '$CTX' (found '$current')." >&2; exit 1; }
echo "== Nodes =="; kubectl --context "$CTX" get nodes -o wide
echo "== Storage resources =="; kubectl --context "$CTX" get storageclass,pv
echo "== Namespace resources =="; kubectl --context "$CTX" -n storage-lab get pods,pvc,deploy
echo "== Persistence marker =="
kubectl --context "$CTX" -n storage-lab exec deploy/storage-writer -- cat /data/marker.txt
echo "== CSI inventory =="
kubectl --context "$CTX" get csidrivers || true
kubectl --context "$CTX" get volumeattachments || true
