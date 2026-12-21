# Kubernetes RBAC POC

A reproducible lab for ServiceAccounts, Roles, RoleBindings, ClusterRoles, ClusterRoleBindings, least privilege, namespace boundaries and authorization tests.

## Objectives
- Distinguish authentication from authorization and understand RBAC.
- Compare namespace-scoped Role/RoleBinding with cluster-scoped ClusterRole/ClusterRoleBinding.
- Grant read-only access without exposing Secrets.
- Test allowed and denied operations as ServiceAccounts.
- Inspect permissions and clean up safely.

## Prerequisites
- kubectl configured for a disposable Kubernetes cluster (k3d, kind, Minikube or lab cluster).
- Permission to create namespaces and RBAC objects.
- Bash.

This POC does not create a cluster. It creates namespace rbac-poc plus two named cluster-scoped RBAC objects. Review manifests before applying to a shared cluster.

## Design

| Identity | Binding | Scope | Permissions |
|---|---|---|---|
| rbac-viewer | RoleBinding | rbac-poc | get/list/watch Pods, Services, Deployments, ConfigMaps |
| rbac-node-reader | ClusterRoleBinding | cluster-wide | get/list/watch Nodes |

The viewer cannot read Secrets, create/delete workloads, or read the same namespaced resources in another namespace. The node reader can read Nodes but not Pods or Secrets.

## Run

From the repository root:

~~~bash
kubectl config current-context
kubectl get nodes
bash security/rbac/scripts/01-deploy.sh
bash security/rbac/scripts/02-test-rbac.sh
~~~

Inspect:

~~~bash
kubectl get sa,role,rolebinding -n rbac-poc
kubectl get clusterrole rbac-node-reader-role
kubectl get clusterrolebinding rbac-node-reader-binding
kubectl describe role rbac-viewer-role -n rbac-poc
kubectl auth can-i --list --as=system:serviceaccount:rbac-poc:rbac-viewer -n rbac-poc
~~~

The tests use kubectl --as impersonation. The caller must be authorized to impersonate these ServiceAccounts. Run in a disposable administrator context if necessary; do not grant broad impersonation rights in production just for this lab.

## Test cases

The test script prints PASS/FAIL and exits non-zero on any failed assertion.

| ID | Identity | Action | Expected |
|---|---|---|---|
| RBAC-01 | rbac-viewer | list Pods in rbac-poc | Allow |
| RBAC-02 | rbac-viewer | get Services in rbac-poc | Allow |
| RBAC-03 | rbac-viewer | list Deployments in rbac-poc | Allow |
| RBAC-04 | rbac-viewer | get ConfigMaps in rbac-poc | Allow |
| RBAC-05 | rbac-viewer | get Secrets in rbac-poc | Deny |
| RBAC-06 | rbac-viewer | create Pods in rbac-poc | Deny |
| RBAC-07 | rbac-viewer | delete Deployments in rbac-poc | Deny |
| RBAC-08 | rbac-viewer | list Pods in default namespace | Deny |
| RBAC-09 | rbac-node-reader | list Nodes cluster-wide | Allow |
| RBAC-10 | rbac-node-reader | list Pods in rbac-poc | Deny |
| RBAC-11 | rbac-node-reader | get Secrets in rbac-poc | Deny |

## Concepts and troubleshooting

- A Role grants permissions in one namespace. A RoleBinding grants those permissions to subjects in that namespace.
- A ClusterRole defines reusable or cluster-scoped permissions. A ClusterRoleBinding grants its permissions cluster-wide.
- RBAC is additive; there are no explicit deny rules. A denied check means no applicable binding grants that action.
- ConfigMaps can contain sensitive data. Do not store credentials in them.
- Authorization evaluates verb, API group, resource and namespace.

Common failures:
- Forbidden during apply: the current identity cannot create one or more RBAC resources.
- Impersonation forbidden: the caller cannot use --as. Use an authorized lab context.
- An expected-deny test passes unexpectedly: inspect all RoleBindings and ClusterRoleBindings; another binding may independently grant access.
- Resource not found: check resource names with kubectl api-resources.

## Cleanup

~~~bash
bash security/rbac/scripts/99-cleanup.sh
~~~

Cleanup removes only the two named cluster RBAC objects and namespace rbac-poc after confirmation. It does not delete a cluster or change context.

## Production guidance

Use dedicated ServiceAccounts, narrow verbs/resources, namespace-scoped Roles where possible, short-lived projected tokens and regular access reviews. Avoid wildcards, long-lived token Secrets and default ServiceAccount bindings. Treat cluster-admin and broad impersonation as privileged access.
