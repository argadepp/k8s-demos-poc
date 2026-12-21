#!/usr/bin/env bash
set -Eeuo pipefail

CLUSTER_NAME="${CLUSTER_NAME:-cilium-lab}"

if ! command -v k3d >/dev/null 2>&1; then
  echo "ERROR: k3d command not found." >&2
  exit 1
fi

if ! k3d cluster list -o json | grep -q '"name":"'${CLUSTER_NAME}'"'; then
  echo "No k3d cluster named '$CLUSTER_NAME' found. Nothing to delete."
  exit 0
fi

echo "About to delete ONLY k3d cluster: $CLUSTER_NAME"
echo "This permanently removes all workloads and local cluster data in that cluster."
read -r -p "Type '$CLUSTER_NAME' to confirm: " confirmation

if [[ "$confirmation" != "$CLUSTER_NAME" ]]; then
  echo "Confirmation did not match. Nothing deleted."
  exit 1
fi

k3d cluster delete "$CLUSTER_NAME"
echo "Deleted k3d cluster '$CLUSTER_NAME'."
