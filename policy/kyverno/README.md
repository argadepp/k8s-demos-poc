# Kyverno Policy Engine Lab

Hands-on admission-control lab using Kyverno ClusterPolicies.

## What you will learn
- Install and inspect Kyverno.
- Enforce required labels and disallow mutable `latest` image tags.
- Understand Enforce mode and namespace-scoped policy matching.
- Verify policy behavior using server-side dry-run requests.
- Review PolicyReports and clean up safely.

## Prerequisites
- kubectl, Helm 3 and access to a disposable Kubernetes cluster.
- Cluster-admin or equivalent permissions to install CRDs and admission webhooks.
- The active context must be the intended lab cluster.

## Install

From the repository root:

```bash
bash policy/kyverno/scripts/01-install.sh
```

This installs Kyverno into namespace kyverno. For production reproducibility, pin and review a chart version rather than relying on the chart repository's current default.

## Apply lab policies

```bash
kubectl apply -f policy/kyverno/manifests/00-namespace.yaml
kubectl apply -f policy/kyverno/policies/10-require-labels.yaml
kubectl apply -f policy/kyverno/policies/20-disallow-latest-tag.yaml
```

Both policies are scoped to Pods in namespace kyverno-poc. Required labels are app and owner. The image policy rejects the mutable :latest tag; it does not currently reject untagged image references.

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
kubectl get clusterpolicies
kubectl describe clusterpolicy require-app-owner-labels
kubectl describe clusterpolicy disallow-latest-tag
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
- Policy kind not found: verify CRDs are Established and the chart installation completed.
- Unexpected allow: check policy match/exclude rules, validationFailureAction and namespace scope.
- Unexpected deny: inspect the admission response and policy conditions.
- Start in a disposable cluster. Admission policies can block deployments. Use Audit to observe before switching to Enforce in production.
