#!/usr/bin/env bash
set -uo pipefail
NAMESPACE="rbac-poc"
VIEWER="system:serviceaccount:\${NAMESPACE}:rbac-viewer"
NODE_READER="system:serviceaccount:\${NAMESPACE}:rbac-node-reader"
PASS=0
FAIL=0
kubectl get namespace "$NAMESPACE" >/dev/null 2>&1 || { echo "Run 01-deploy.sh first."; exit 1; }

check() {
  local id="$1" description="$2" expected="$3"
  shift 3
  local actual
  actual="$(kubectl auth can-i "$@" 2>&1)"
  if [[ "$actual" == "$expected" ]]; then
    printf 'PASS %-9s %s (expected %s)\n' "$id" "$description" "$expected"
    PASS=$((PASS + 1))
  else
    printf 'FAIL %-9s %s (expected %s, got %s)\n' "$id" "$description" "$expected" "$actual"
    FAIL=$((FAIL + 1))
  fi
}

echo "Testing as $VIEWER"
check RBAC-01 "viewer list pods in rbac-poc" yes --as="$VIEWER" -n "$NAMESPACE" list pods
check RBAC-02 "viewer get services in rbac-poc" yes --as="$VIEWER" -n "$NAMESPACE" get services
check RBAC-03 "viewer list deployments in rbac-poc" yes --as="$VIEWER" -n "$NAMESPACE" list deployments.apps
check RBAC-04 "viewer get configmaps in rbac-poc" yes --as="$VIEWER" -n "$NAMESPACE" get configmaps
check RBAC-05 "viewer get secrets in rbac-poc" no --as="$VIEWER" -n "$NAMESPACE" get secrets
check RBAC-06 "viewer create pods in rbac-poc" no --as="$VIEWER" -n "$NAMESPACE" create pods
check RBAC-07 "viewer delete deployments in rbac-poc" no --as="$VIEWER" -n "$NAMESPACE" delete deployments.apps
check RBAC-08 "viewer list pods in default namespace" no --as="$VIEWER" -n default list pods

echo
echo "Testing as $NODE_READER"
check RBAC-09 "node-reader list nodes cluster-wide" yes --as="$NODE_READER" list nodes
check RBAC-10 "node-reader list pods in rbac-poc" no --as="$NODE_READER" -n "$NAMESPACE" list pods
check RBAC-11 "node-reader get secrets in rbac-poc" no --as="$NODE_READER" -n "$NAMESPACE" get secrets
echo
echo "Summary: $PASS passed, $FAIL failed."
[[ "$FAIL" -eq 0 ]]
