#!/usr/bin/env bash
set -euo pipefail
echo "This removes the Gatekeeper POC constraints, templates and namespace only."
read -r -p "Type gatekeeper-poc to confirm: " answer
[[ "$answer" == "gatekeeper-poc" ]] || { echo "Cancelled."; exit 0; }
kubectl delete k8srequiredlabels require-app-owner-labels --ignore-not-found
kubectl delete k8sapprovedrepositories approved-image-repositories --ignore-not-found
kubectl delete constrainttemplate k8srequiredlabels k8sapprovedrepositories --ignore-not-found
kubectl delete namespace gatekeeper-poc --ignore-not-found
echo "Gatekeeper POC policy resources removed. Controller remains installed."
