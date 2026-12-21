#!/usr/bin/env bash
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "\${BASH_SOURCE[0]}")/.." && pwd)"
CONTEXT="$(kubectl config current-context)"
[[ -n "$CONTEXT" ]] || { echo "No current context." >&2; exit 1; }
echo "Current context: $CONTEXT"
echo "Creates namespace rbac-poc and two named cluster RBAC objects."
read -r -p "Continue? [y/N] " answer
[[ "$answer" =~ ^[Yy]$ ]] || { echo "Cancelled."; exit 0; }
kubectl apply -f "$ROOT_DIR/manifests/00-namespace.yaml"
kubectl apply -f "$ROOT_DIR/manifests/10-sample-resources.yaml"
kubectl apply -f "$ROOT_DIR/manifests/20-namespace-role.yaml"
kubectl apply -f "$ROOT_DIR/manifests/30-cluster-role.yaml"
echo "Deployed. Run: bash security/rbac/scripts/02-test-rbac.sh"
