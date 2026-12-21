#!/usr/bin/env bash
set -Eeuo pipefail

CLUSTER_NAME="${CLUSTER_NAME:-cilium-lab}"
CILIUM_VERSION="${CILIUM_VERSION:-1.20.5}"
POD_CIDR="${POD_CIDR:-10.42.0.0/16}"
K3D_SERVERS="${K3D_SERVERS:-1}"
K3D_AGENTS="${K3D_AGENTS:-1}"

for bin in docker kubectl k3d helm; do
  command -v "$bin" >/dev/null 2>&1 || {
    echo "ERROR: required command not found: $bin" >&2
    exit 1
  }
done

docker info >/dev/null 2>&1 || {
  echo "ERROR: Docker is not reachable from this shell." >&2
  exit 1
}

if k3d cluster list -o json | grep -q '"name":"'"${CLUSTER_NAME}"'"'; then
  echo "ERROR: k3d cluster '$CLUSTER_NAME' already exists. Refusing to overwrite it." >&2
  echo "Inspect it with: k3d cluster list" >&2
  exit 1
fi

echo "Creating isolated k3d cluster: $CLUSTER_NAME"
k3d cluster create "$CLUSTER_NAME" \
  --servers "$K3D_SERVERS" \
  --agents "$K3D_AGENTS" \
  -p "127.0.0.1:8080:80@loadbalancer" \
  -p "127.0.0.1:8443:443@loadbalancer" \
  --k3s-arg "--flannel-backend=none@server:*" \
  --k3s-arg "--disable-network-policy@server:*" \
  --k3s-arg "--disable-kube-proxy@server:*" \
  --k3s-arg "--disable=traefik@server:*"

CONTEXT="k3d-$CLUSTER_NAME"
kubectl config use-context "$CONTEXT"

# kube-proxy is disabled, so Cilium must reach the API server directly
# during bootstrap instead of relying on the Kubernetes ClusterIP (10.43.0.1).
SERVER_CONTAINER="k3d-${CLUSTER_NAME}-server-0"
API_SERVER_IP="$(docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' "$SERVER_CONTAINER")"
if [[ -z "$API_SERVER_IP" ]]; then
  echo "ERROR: Could not determine the k3d server container IP: $SERVER_CONTAINER" >&2
  exit 1
fi
API_SERVER_PORT=6443
echo "Cilium API endpoint: https://${API_SERVER_IP}:${API_SERVER_PORT}"

echo "Adding official Cilium Helm repository"
helm repo add cilium https://helm.cilium.io/
helm repo update

echo "Installing Cilium $CILIUM_VERSION with Hubble components"
helm upgrade --install cilium cilium/cilium \
  --version "$CILIUM_VERSION" \
  --namespace kube-system \
  --set operator.replicas=1 \
  --set ipam.mode=cluster-pool \
  --set "ipam.operator.clusterPoolIPv4PodCIDRList={${POD_CIDR}}" \
  --set kubeProxyReplacement=true \
  --set k8sServiceHost="$API_SERVER_IP" \
  --set k8sServicePort="$API_SERVER_PORT" \
  --set ingressController.enabled=true \
  --set ingressController.loadbalancerMode=shared \
  --set hubble.enabled=true \
  --set hubble.relay.enabled=true \
  --set hubble.ui.enabled=true \
  --wait --timeout 10m

echo "Waiting for Cilium DaemonSet and operator"
kubectl -n kube-system rollout status ds/cilium --timeout=5m
kubectl -n kube-system rollout status deploy/cilium-operator --timeout=5m

echo "Cluster nodes:"
kubectl get nodes -o wide

echo "Cilium and Hubble workloads:"
kubectl get pods -n kube-system -o wide | grep -E 'cilium|hubble' || true
kubectl get svc -n kube-system | grep hubble || true

echo "Installation complete."
echo "Run: kubectl config use-context $CONTEXT"
echo "Run: kubectl get nodes"
