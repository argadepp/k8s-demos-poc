#!/usr/bin/env bash
set -euo pipefail
for cmd in docker kubectl k3d; do
  command -v "$cmd" >/dev/null 2>&1 || { echo "ERROR: required command not found: $cmd" >&2; exit 1; }
done
docker info >/dev/null
echo "Preflight passed."
docker --version
kubectl version --client
k3d version
