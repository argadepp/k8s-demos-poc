# Kubernetes Demos & POCs

A collection of isolated, reproducible Kubernetes demonstrations.

## Demos

- [Cilium networking, Hubble and NetworkPolicy](networking/cilium/README.md)
- [Kubernetes RBAC, least privilege and authorization test cases](security/rbac/README.md)
- [OPA Gatekeeper policy-as-code lab](policy/opa-gatekeeper/README.md)
- [Kyverno policy-as-code lab](policy/kyverno/README.md)
- [Kubernetes storage: Volumes, PV/PVC, StorageClasses, dynamic provisioning and CSI](storage/kubernetes-storage/README.md)

Each demo has its own prerequisites, deployment, verification and cleanup instructions. Read the demo-specific README before running scripts: some scripts create or delete local Kubernetes clusters.

## Repository conventions

- Keep each POC in its own directory.
- Use dedicated cluster names and namespaces.
- Provide idempotent setup where practical.
- Include verification, troubleshooting and cleanup steps.
- Never delete or modify an unrelated Kubernetes context or cluster.
