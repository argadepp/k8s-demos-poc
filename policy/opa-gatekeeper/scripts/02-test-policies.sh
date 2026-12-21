#!/usr/bin/env bash
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
NAMESPACE="gatekeeper-poc"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"; kubectl delete namespace gatekeeper-test-outside --ignore-not-found --wait=false >/dev/null 2>&1 || true' EXIT

kubectl get namespace "$NAMESPACE" >/dev/null 2>&1 || kubectl apply -f "$ROOT_DIR/manifests/00-namespace.yaml"
kubectl wait --for=condition=Established crd/k8srequiredlabels.constraints.gatekeeper.sh --timeout=120s
kubectl wait --for=condition=Established crd/k8sapprovedrepositories.constraints.gatekeeper.sh --timeout=120s
sleep 5

make_pod() {
  local file="$1" ns="$2" labels="$3" image="$4"
  cat > "$file" <<EOF
apiVersion: v1
kind: Pod
metadata:
  name: gatekeeper-policy-test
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
check OPA-01 allow "$GOOD"

MISSING="$TMP_DIR/missing-owner.yaml"
make_pod "$MISSING" "$NAMESPACE" '    app: demo' 'registry.k8s.io/pause:3.10'
check OPA-02 deny "$MISSING"

BAD_IMAGE="$TMP_DIR/bad-image.yaml"
make_pod "$BAD_IMAGE" "$NAMESPACE" '    app: demo
    owner: platform' 'docker.io/library/nginx:latest'
check OPA-03 deny "$BAD_IMAGE"

MISSING_BOTH="$TMP_DIR/missing-both.yaml"
make_pod "$MISSING_BOTH" "$NAMESPACE" '    purpose: test' 'registry.k8s.io/pause:3.10'
check OPA-04 deny "$MISSING_BOTH"

kubectl create namespace gatekeeper-test-outside >/dev/null 2>&1 || true
OUTSIDE="$TMP_DIR/outside.yaml"
make_pod "$OUTSIDE" gatekeeper-test-outside '    purpose: test' 'docker.io/library/nginx:latest'
check OPA-05 allow "$OUTSIDE"
echo "All Gatekeeper policy tests passed."
