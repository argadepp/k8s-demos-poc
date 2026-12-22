# Kyverno Policy Engine Lab

Hands-on admission-control lab using Kyverno CEL-based `ValidatingPolicy` resources.

## What you will learn
- Install and inspect Kyverno.
- Enforce required labels and disallow mutable `latest` image tags.
- Understand CEL validation, Deny actions and namespace-scoped policy matching.
- Verify policy behavior using server-side dry-run requests.
- Review PolicyReports and clean up safely.

## Prerequisites
- kubectl, Helm 3 and access to a disposable Kubernetes cluster.
- Cluster-admin or equivalent permissions to install CRDs and admission webhooks.
- The active context must be the intended lab cluster.
- Kyverno v1.19 or later with the `policies.kyverno.io/v1` policy APIs installed. Kyverno v1.20 no longer accepts legacy `kyverno.io/v1 ClusterPolicy` create/update requests.

## Install

From the repository root:

```bash
bash policy/kyverno/scripts/01-install.sh
```

This installs Kyverno into namespace kyverno. For production reproducibility, pin and review a chart version rather than relying on the chart repository's current default.

## Apply lab policies

```bash
kubectl apply -f policy/kyverno/manifests/00-namespace.yaml
kubectl apply -f policy/kyverno/policies/
```

The lab uses two CEL-based `ValidatingPolicy` resources:
- `require-app-owner-labels`: Pods in namespace `kyverno-poc` must have non-empty `app` and `owner` labels.
- `disallow-latest-tag`: Pods in namespace `kyverno-poc` cannot use an image ending in `:latest` in the regular `containers` list.

Both policies deny CREATE and UPDATE requests. The image policy retains the original lab scope: it checks regular containers and does not currently check init containers or ephemeral containers. It does not reject untagged image references.

## Test cases

```bash
bash policy/kyverno/scripts/02-test-policies.sh
```

| ID | Test | Expected |
|---|---|---|
| KYV-01 | Pod with required labels and explicit image tag | Allow |
| KYV-02 | Pod missing owner label | Deny |
| KYV-03 | Pod using latest tag | Deny |
| KYV-04 | Pod with a valid explicit non-latest tag | Allow |
| KYV-05 | Pod in namespace outside policy scope | Allow |

Tests use server-side dry-run and do not persist test Pods. The outside-scope test creates and removes a temporary namespace.

## Inspect

```bash
kubectl get validatingpolicies.policies.kyverno.io
kubectl describe validatingpolicy require-app-owner-labels
kubectl describe validatingpolicy disallow-latest-tag
kubectl get policyreports -A
kubectl get pods -n kyverno
```

PolicyReports are generated for applicable resources and background scans; admission denials are visible in kubectl output and Kyverno controller logs.

## Cleanup

```bash
bash policy/kyverno/scripts/99-cleanup.sh
```

Removes only the two lab policies and kyverno-poc namespace. The Kyverno controller remains installed.

## Troubleshooting and safety
- Webhook errors: wait for Kyverno admission controller to become Ready.
- Policy kind not found: verify the `validatingpolicies.policies.kyverno.io` CRD is Established and the chart installation completed.
- Unexpected allow: check policy match conditions, validationActions and namespace scope.
- Unexpected deny: inspect the admission response and Kyverno controller logs.
- Start in a disposable cluster. Admission policies can block deployments. Use `Warn` while observing behavior before switching to `Deny` in production.

## API migration note

Kyverno v1.20 removed execution and create/update support for legacy `kyverno.io/v1 ClusterPolicy` resources. This lab uses the replacement `policies.kyverno.io/v1 ValidatingPolicy` API and CEL expressions. See the [official migration guide](https://kyverno.io/docs/guides/migration-to-cel/).
