#!/usr/bin/env bash
set -euo pipefail
CONTEXT="$(kubectl config current-context)"
[[ -n "$CONTEXT" ]] || { echo "No current Kubernetes context." >&2; exit 1; }
echo "Target context: $CONTEXT"
read -r -p "Install Kyverno into this cluster? [y/N] " answer
[[ "$answer" =~ ^[Yy]$ ]] || { echo "Cancelled."; exit 0; }
helm repo add kyverno https://kyverno.github.io/kyverno/
helm repo update kyverno
helm upgrade --install kyverno kyverno/kyverno --namespace kyverno --create-namespace --wait --timeout 5m
kubectl rollout status deployment/kyverno-admission-controller -n kyverno --timeout=180s
