# OPA Gatekeeper Admission Control Lab

Hands-on policy-as-code lab using OPA Gatekeeper, ConstraintTemplates and Constraints.

## What you will learn
- How Gatekeeper validates Kubernetes admission requests using Rego.
- Difference between a ConstraintTemplate (policy logic/schema) and a Constraint (policy configuration).
- Enforce required labels and approved container image registries.
- Test allowed and denied resources using server-side dry-run.
- Read violations and understand audit versus admission enforcement.

## Prerequisites
- kubectl, Helm 3 and access to a disposable Kubernetes cluster.
- Cluster-admin or equivalent permissions to install admission webhooks and CRDs.
- The active context must be the intended lab cluster.

## Install Gatekeeper

From repository root:

```bash
bash policy/opa-gatekeeper/scripts/01-install.sh
```

The script installs the Gatekeeper Helm chart into gatekeeper-system. It does not create or delete a Kubernetes cluster. For reproducible production use, pin and review a chart version rather than relying on the chart repository's current default.

## Apply policies

```bash
kubectl apply -f policy/opa-gatekeeper/policies/10-required-labels-template.yaml
kubectl apply -f policy/opa-gatekeeper/policies/11-required-labels-constraint.yaml
kubectl apply -f policy/opa-gatekeeper/policies/20-approved-repositories-template.yaml
kubectl apply -f policy/opa-gatekeeper/policies/21-approved-repositories-constraint.yaml
```

Policies target Pods in namespace gatekeeper-poc. Create the namespace first:

```bash
kubectl apply -f policy/opa-gatekeeper/manifests/00-namespace.yaml
```

## Test cases

Run:

```bash
bash policy/opa-gatekeeper/scripts/02-test-policies.sh
```

| ID | Test | Expected |
|---|---|---|
| OPA-01 | Pod with app and owner labels and approved image | Allow |
| OPA-02 | Pod missing owner label | Deny |
| OPA-03 | Pod using unapproved registry | Deny |
| OPA-04 | Pod missing both required labels | Deny |
| OPA-05 | Pod in a namespace outside the policy match scope | Allow |

The test script uses kubectl apply --dry-run=server, so no test Pod is persisted. It requires the admission webhook to be ready. The test for another namespace uses an ephemeral namespace created for the test and removes it afterward.

## Inspect violations

```bash
kubectl get constrainttemplates
kubectl get constraints
kubectl get k8srequiredlabels
kubectl get k8sapprovedrepositories
kubectl describe k8srequiredlabels require-app-owner-labels
kubectl describe k8sapprovedrepositories approved-image-repositories
kubectl get pods -n gatekeeper-system
```

Gatekeeper also audits existing objects. Check each Constraint's status and violations; admission tests alone do not prove audit results.

## Cleanup

```bash
bash policy/opa-gatekeeper/scripts/99-cleanup.sh
```

Cleanup removes only the POC constraints, templates and gatekeeper-poc namespace. It intentionally leaves the Gatekeeper controller installed so other labs are not disrupted. Remove the controller separately only if this cluster is dedicated to this lab.

## Troubleshooting
- Webhook connection errors: wait for Gatekeeper controller pods and webhook endpoints to become Ready.
- Constraint kind not found: wait for the ConstraintTemplate CRD to become Established before applying its Constraint.
- A denied test unexpectedly passes: check namespace match labels, Constraint enforcementAction, and whether the policy was applied successfully.
- A test fails with an API error rather than a policy denial: inspect webhook/controller logs and CRD status.

## Safety
Admission policies can block workload deployments. Start in a disposable cluster, use narrow match scopes, and validate policy changes before enforcing them in production. Do not treat audit output as equivalent to admission enforcement.
