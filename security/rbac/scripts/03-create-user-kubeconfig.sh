#!/usr/bin/env bash
set -euo pipefail

NAMESPACE="${2:-rbac-poc}"
SA_NAME="${1:-demo-user}"
OUTPUT="${3:-./${SA_NAME}-kubeconfig}"
TOKEN_MODE="${4:-short-lived}"

if [[ "$TOKEN_MODE" != "short-lived" && "$TOKEN_MODE" != "legacy-secret" ]]; then
  echo "Usage: $0 [service-account-name] [namespace] [output-file] [short-lived|legacy-secret]" >&2
  exit 2
fi
command -v kubectl >/dev/null || { echo "kubectl is required." >&2; exit 1; }
command -v base64 >/dev/null || { echo "base64 is required." >&2; exit 1; }

CONTEXT="$(kubectl config current-context)"
[[ -n "$CONTEXT" ]] || { echo "No current context." >&2; exit 1; }
CLUSTER_NAME="$(kubectl config view --minify -o jsonpath='{.contexts[0].context.cluster}')"
SERVER="$(kubectl config view --raw --minify -o jsonpath='{.clusters[0].cluster.server}')"
CA_DATA="$(kubectl config view --raw --minify -o jsonpath='{.clusters[0].cluster.certificate-authority-data}')"
if [[ -z "$SERVER" || -z "$CA_DATA" || -z "$CLUSTER_NAME" ]]; then
  echo "Could not read current cluster server/CA data. Ensure the current kubeconfig embeds certificate-authority-data." >&2
  exit 1
fi

kubectl get namespace "$NAMESPACE" >/dev/null
kubectl create serviceaccount "$SA_NAME" -n "$NAMESPACE" --dry-run=client -o yaml | kubectl apply -f -
BINDING_NAME="${SA_NAME}-viewer"
kubectl create rolebinding "$BINDING_NAME" -n "$NAMESPACE" \
  --role=rbac-viewer-role \
  --serviceaccount="$NAMESPACE:$SA_NAME" \
  --dry-run=client -o yaml | kubectl apply -f -

if [[ "$TOKEN_MODE" == "short-lived" ]]; then
  TOKEN="$(kubectl create token "$SA_NAME" -n "$NAMESPACE" --duration=1h)"
else
  echo "WARNING: legacy-secret creates a persistent bearer token Secret. Use only in this disposable lab."
  SECRET_NAME="${SA_NAME}-manual-token"
  kubectl apply -f - <<EOF
apiVersion: v1
kind: Secret
metadata:
  name: $SECRET_NAME
  namespace: $NAMESPACE
  annotations:
    kubernetes.io/service-account.name: $SA_NAME
type: kubernetes.io/service-account-token
EOF
  for attempt in {1..30}; do
    TOKEN="$(kubectl get secret "$SECRET_NAME" -n "$NAMESPACE" -o jsonpath='{.data.token}' 2>/dev/null || true)"
    [[ -n "$TOKEN" ]] && break
    sleep 2
  done
  [[ -n "${TOKEN:-}" ]] || { echo "Token was not populated in Secret." >&2; exit 1; }
  TOKEN="$(printf '%s' "$TOKEN" | base64 --decode)"
fi

umask 077
cat > "$OUTPUT" <<EOF
apiVersion: v1
kind: Config
clusters:
- name: $CLUSTER_NAME
  cluster:
    server: $SERVER
    certificate-authority-data: $CA_DATA
users:
- name: $NAMESPACE-$SA_NAME
  user:
    token: $TOKEN
contexts:
- name: $NAMESPACE-$SA_NAME@$CLUSTER_NAME
  context:
    cluster: $CLUSTER_NAME
    namespace: $NAMESPACE
    user: $NAMESPACE-$SA_NAME
current-context: $NAMESPACE-$SA_NAME@$CLUSTER_NAME
EOF
chmod 600 "$OUTPUT"
unset TOKEN
echo "Created kubeconfig: $OUTPUT"
echo "Identity: system:serviceaccount:$NAMESPACE:$SA_NAME"
echo "RoleBinding: $BINDING_NAME -> Role/rbac-viewer-role (namespace $NAMESPACE)"
if [[ "$TOKEN_MODE" == "short-lived" ]]; then
  echo "Token lifetime requested: 1 hour (API server may cap it). No token Secret was created."
else
  echo "Legacy token Secret: $SECRET_NAME (long-lived; delete it when finished)."
fi
echo
echo "Test access:"
echo "  KUBECONFIG='$OUTPUT' kubectl auth whoami"
echo "  KUBECONFIG='$OUTPUT' kubectl get pods -n $NAMESPACE"
echo "  KUBECONFIG='$OUTPUT' kubectl get secrets -n $NAMESPACE  # expected: Forbidden"
echo
echo "Protect this kubeconfig like a password. Delete it securely when finished."
