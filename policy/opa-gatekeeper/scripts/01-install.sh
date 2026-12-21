#!/usr/bin/env bash
set -euo pipefail
CONTEXT="$(kubectl config current-context)"
[[ -n "$CONTEXT" ]] || { echo "No current Kubernetes context." >&2; exit 1; }
echo "Target context: $CONTEXT"
read -r -p "Install Gatekeeper into this cluster? [y/N] " answer
[[ "$answer" =~ ^[Yy]$ ]] || { echo "Cancelled."; exit 0; }
helm repo add gatekeeper https://open-policy-agent.github.io/gatekeeper/charts
helm repo update gatekeeper
helm upgrade --install gatekeeper gatekeeper/gatekeeper --namespace gatekeeper-system --create-namespace --wait --timeout 5m
kubectl rollout status deployment/gatekeeper-controller-manager -n gatekeeper-system --timeout=180s
