#!/usr/bin/env bash
set -euo pipefail
NAMESPACE="kyverno-poc"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"; kubectl delete namespace kyverno-test-outside --ignore-not-found --wait=false >/dev/null 2>&1 || true' EXIT

kubectl wait --for=condition=Established crd/validatingpolicies.policies.kyverno.io --timeout=120s
kubectl get namespace "$NAMESPACE" >/dev/null 2>&1 || kubectl apply -f "$SCRIPT_DIR/../manifests/00-namespace.yaml"
kubectl rollout status deployment/kyverno-admission-controller -n kyverno --timeout=180s

make_pod() {
  local file="$1" ns="$2" labels="$3" image="$4"
  cat > "$file" <<EOF
apiVersion: v1
kind: Pod
metadata:
  name: kyverno-policy-test
  namespace: $ns
  labels:
$labels
spec:
  containers:
    - name: test
      image: $image
EOF
}

check() {
  local id="$1" expected="$2" file="$3" output rc
  set +e
  output="$(kubectl apply --dry-run=server -f "$file" 2>&1)"
  rc=$?
  set -e
  if [[ "$expected" == "allow" && $rc -eq 0 ]] || [[ "$expected" == "deny" && $rc -ne 0 ]]; then
    echo "PASS $id expected=$expected"
  else
    echo "FAIL $id expected=$expected"
    echo "$output"
    return 1
  fi
}

GOOD="$TMP_DIR/good.yaml"
make_pod "$GOOD" "$NAMESPACE" '    app: demo
    owner: platform' 'registry.k8s.io/pause:3.10'
check KYV-01 allow "$GOOD"

MISSING="$TMP_DIR/missing-owner.yaml"
make_pod "$MISSING" "$NAMESPACE" '    app: demo' 'registry.k8s.io/pause:3.10'
check KYV-02 deny "$MISSING"

LATEST="$TMP_DIR/latest.yaml"
make_pod "$LATEST" "$NAMESPACE" '    app: demo
    owner: platform' 'registry.k8s.io/pause:latest'
check KYV-03 deny "$LATEST"

EXPLICIT="$TMP_DIR/explicit-tag.yaml"
make_pod "$EXPLICIT" "$NAMESPACE" '    app: demo
    owner: platform' 'registry.k8s.io/pause:3.10'
check KYV-04 allow "$EXPLICIT"

kubectl create namespace kyverno-test-outside >/dev/null 2>&1 || true
OUTSIDE="$TMP_DIR/outside.yaml"
make_pod "$OUTSIDE" kyverno-test-outside '    purpose: test' 'docker.io/library/nginx:latest'
check KYV-05 allow "$OUTSIDE"

echo "All Kyverno ValidatingPolicy tests passed."
