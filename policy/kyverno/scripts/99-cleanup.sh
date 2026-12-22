#!/usr/bin/env bash
set -euo pipefail
echo "This removes the Kyverno POC policies and namespace only."
read -r -p "Type kyverno-poc to confirm: " answer
[[ "$answer" == "kyverno-poc" ]] || { echo "Cancelled."; exit 0; }
kubectl delete validatingpolicy require-app-owner-labels disallow-latest-tag --ignore-not-found
kubectl delete namespace kyverno-poc --ignore-not-found
echo "Kyverno POC policy resources removed. Controller remains installed."
