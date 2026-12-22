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

## How RBAC works

```mermaid
flowchart TD
    U["User / kubectl client"] -->|"Presents token or certificate"| A["API Server: Authentication"]
    A -->|"Resolves identity and groups"| Z["Authorization: RBAC"]
    S["Subject: User / Group / ServiceAccount"] --> B["RoleBinding or ClusterRoleBinding"]
    B -->|"References roleRef"| R["Role or ClusterRole rules"]
    Z -->|"Checks verb, API group, resource and namespace"| R
    Z -->|"Allowed"| Q["API operation proceeds"]
    Z -->|"No matching allow rule"| D["403 Forbidden"]
```

### Namespace scope versus cluster scope

```mermaid
flowchart TB
    C["Kubernetes cluster"] --> N1["Namespace: rbac-poc"]
    C --> N2["Namespace: default"]
    CR["ClusterRole + ClusterRoleBinding"] -->|"Cluster-wide grant"| C
    R["Role + RoleBinding"] -->|"Grant only inside"| N1
    N1 --> SA["ServiceAccount: demo-user"]
    SA --> P["Allowed: list Pods in rbac-poc"]
    SA -.-> X["Denied: read Secrets"]
    SA -.-> Y["Denied: list Pods in default"]
```

### Request flow

1. kubectl reads the user's dedicated kubeconfig and presents its bearer token.
2. The API server authenticates the token and resolves an identity such as `system:serviceaccount:rbac-poc:demo-user`.
3. The RBAC authorizer checks applicable RoleBindings in the requested namespace and ClusterRoleBindings.
4. The referenced role rules are compared with the requested verb, API group, resource and namespace.
5. A matching rule allows the request. If no applicable rule grants it, the API server returns `403 Forbidden`. RBAC has no explicit deny rules.

## Create a separate ServiceAccount and kubeconfig

This is the hands-on user access exercise. Run after `01-deploy.sh` has created the POC Role:

```bash
bash security/rbac/scripts/03-create-user-kubeconfig.sh demo-user rbac-poc ./demo-user.kubeconfig
```

The script:
- Creates ServiceAccount `demo-user` in `rbac-poc`.
- Creates a RoleBinding named `demo-user-viewer` that binds it to the existing namespace-scoped `rbac-viewer-role`.
- Requests a one-hour token using `kubectl create token` (the API server may cap the duration).
- Writes a separate kubeconfig with the current cluster API endpoint and CA data.
- Sets restrictive local file permissions (0600).

Test the new identity:

```bash
KUBECONFIG=./demo-user.kubeconfig kubectl auth whoami
KUBECONFIG=./demo-user.kubeconfig kubectl get pods -n rbac-poc
KUBECONFIG=./demo-user.kubeconfig kubectl get secrets -n rbac-poc
# The final command should return Forbidden.
```

The generated kubeconfig is a credential. Do not commit it, upload it, paste it into chat, or share it. Delete it after the exercise. The one-hour token expires; generate a fresh kubeconfig when needed. If the current kubeconfig references a separate CA file rather than embedding certificate-authority-data, the script stops rather than producing an incomplete kubeconfig.

### Optional legacy ServiceAccount token Secret

For learning how older clusters represented ServiceAccount credentials, the script supports an explicit legacy mode:

```bash
bash security/rbac/scripts/03-create-user-kubeconfig.sh demo-user-legacy rbac-poc ./demo-user-legacy.kubeconfig legacy-secret
```

This creates a `kubernetes.io/service-account-token` Secret and waits for the controller to populate it. **This is intentionally not the default:** manually created token Secrets are long-lived credentials and are discouraged for normal use. Delete the Secret and kubeconfig when finished. Prefer short-lived tokens from `kubectl create token` or projected tokens for workloads.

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
- Dedicated kubeconfig fails with x509: verify the kubeconfig includes the correct cluster CA data and API endpoint.
- Token is unauthorized: check token expiry, ServiceAccount existence and its RoleBinding.
- Resource not found: check resource names with kubectl api-resources.

## Cleanup

~~~bash
bash security/rbac/scripts/99-cleanup.sh
~~~

Cleanup removes only the two named cluster RBAC objects and namespace rbac-poc after confirmation. This also removes the demo ServiceAccounts, RoleBindings and any legacy token Secret created in that namespace. It does not delete a cluster or change context. Remove generated kubeconfig files from your workstation separately.

## Production guidance

Use dedicated ServiceAccounts, narrow verbs/resources, namespace-scoped Roles where possible, short-lived projected tokens and regular access reviews. Avoid wildcards, long-lived token Secrets and default ServiceAccount bindings. Treat cluster-admin and broad impersonation as privileged access.
