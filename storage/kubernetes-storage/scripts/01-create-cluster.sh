#!/usr/bin/env bash
set -euo pipefail
CLUSTER="storage-lab"
if ! command -v k3d >/dev/null 2>&1 || ! command -v kubectl >/dev/null 2>&1; then
  echo "ERROR: install k3d and kubectl first." >&2; exit 1
fi
if k3d cluster list -o json | grep -q '"name"[[:space:]]*:[[:space:]]*"storage-lab"'; then
  echo "ERROR: k3d cluster '$CLUSTER' already exists. Inspect it manually; this script will not modify it." >&2
  exit 1
fi
k3d cluster create "$CLUSTER" --servers 1 --agents 0 --wait
kubectl config use-context "k3d-$CLUSTER"
kubectl --context "k3d-$CLUSTER" wait --for=condition=Ready node --all --timeout=180s
echo "Created dedicated cluster '$CLUSTER'."
