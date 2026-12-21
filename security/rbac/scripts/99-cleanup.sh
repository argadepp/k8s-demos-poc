#!/usr/bin/env bash
set -euo pipefail
CONTEXT="$(kubectl config current-context)"
echo "Current context: \${CONTEXT:-<none>}"
echo "Removes ClusterRoleBinding/rbac-node-reader-binding, ClusterRole/rbac-node-reader-role and namespace/rbac-poc."
read -r -p "Type rbac-poc to confirm cleanup: " answer
[[ "$answer" == "rbac-poc" ]] || { echo "Cancelled."; exit 0; }
kubectl delete clusterrolebinding rbac-node-reader-binding --ignore-not-found
kubectl delete clusterrole rbac-node-reader-role --ignore-not-found
kubectl delete namespace rbac-poc --ignore-not-found
echo "RBAC POC resources removed."
