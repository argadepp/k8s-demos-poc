#!/usr/bin/env bash
set -euo pipefail
CLUSTER="storage-lab"
CTX="k3d-storage-lab"
current="$(kubectl config current-context 2>/dev/null || true)"
if [[ "$current" != "$CTX" ]]; then
  echo "ERROR: current context must be '$CTX' (found '$current'). Refusing cleanup." >&2
  exit 1
fi
echo "This removes ONLY the dedicated k3d cluster '$CLUSTER' and all resources inside it."
read -r -p "Type 'storage-lab' to confirm: " answer
[[ "$answer" == "$CLUSTER" ]] || { echo "Confirmation did not match; nothing deleted."; exit 1; }
k3d cluster delete "$CLUSTER"
echo "Deleted dedicated cluster '$CLUSTER'."
