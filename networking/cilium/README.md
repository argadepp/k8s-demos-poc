# Cilium + Hubble + Kubernetes NetworkPolicy Lab

This lab provisions a **new isolated k3d cluster** named `cilium-lab`, installs Cilium and Hubble using Helm, deploys sample workloads, and demonstrates Kubernetes NetworkPolicy enforcement and Hubble flow visibility.

> **Safety:** This lab creates and later deletes only the k3d cluster named `cilium-lab`. Do not run cleanup if you have repurposed that cluster or placed workloads/data in it. The setup script refuses to overwrite an existing cluster with this name.

## What you will learn

1. Install Cilium as the Kubernetes CNI using Helm.
2. Enable Hubble Relay and Hubble UI.
3. Understand Cilium's eBPF datapath and kube-proxy replacement.
4. Deploy frontend, backend and untrusted client Pods.
5. Observe default Pod-to-Pod connectivity.
6. Apply a default-deny ingress policy and an allow rule.
7. Verify allowed and denied connections.
8. Inspect network flows through Hubble.
9. Cleanly remove the isolated lab.

## Architecture

```text
Windows host
  |
  | kubectl / Helm / k3d
  v
k3d cluster: cilium-lab
  +-- server node
  +-- agent node
       |
       +-- Cilium agent (DaemonSet)
       +-- Cilium operator
       +-- Hubble Relay
       +-- Hubble UI
       +-- namespace: netpol-demo
             +-- backend (nginx)
             +-- frontend (busybox)
             +-- attacker (busybox)
```

## Prerequisites

- Linux, macOS, or Windows with WSL2 Linux distribution.
- Docker Engine accessible to the shell running k3d.
- `kubectl`, `k3d`, and Helm 3.
- Linux kernel 5.10 or newer recommended for this Cilium release.
- At least 4 GB available memory for a lightweight local lab; 8 GB total host RAM can be tight if other workloads are running.

Check tools:

```bash
docker info
kubectl version --client
k3d version
helm version
uname -r
```

On Windows + WSL2, run all commands inside the same WSL distribution where Docker Engine, k3d, kubectl and Helm are configured. Do not mix Windows and WSL kubeconfig contexts unintentionally.

## Version pinning

The scripts pin Cilium chart version **1.20.5** for repeatability. Change it deliberately after checking the official compatibility and release documentation.

## 1. Create cluster and install Cilium + Hubble

From this directory:

```bash
chmod +x scripts/*.sh
./scripts/01-create-cluster-and-install.sh
```

The script:
- Checks required tools and Docker connectivity.
- Refuses to reuse an existing `cilium-lab` cluster.
- Creates k3d with Flannel, Kubernetes NetworkPolicy controller and kube-proxy disabled.
- Disables Traefik to avoid conflicting with the lab's ingress examples.
- Installs Cilium via the official Helm chart repository.
- Enables cluster-pool IPAM, kube-proxy replacement, Hubble Relay and Hubble UI.
- Waits for Cilium components and checks status.

**Important:** Cilium must be the CNI from cluster bootstrap. Do not install it over an existing Flannel-backed cluster. For the k3s cluster, Flannel and the built-in network-policy controller are disabled before Cilium is installed.

**Kube-proxy-free bootstrap detail:** Because this lab disables kube-proxy, the setup script discovers the k3d server container IP and sets Helm values `k8sServiceHost` and `k8sServicePort=6443`. Cilium must use a directly reachable API endpoint during bootstrap rather than depending on the Kubernetes Service ClusterIP. This is required in kube-proxy-free installations; see the [official Cilium kube-proxy-free guide](https://docs.cilium.io/en/stable/network/kubernetes/kubeproxy-free/).

## 2. Verify cluster

```bash
kubectl config use-context k3d-cilium-lab
kubectl get nodes -o wide
kubectl get pods -n kube-system -o wide
helm list -n kube-system
cilium status --wait
```

The optional Cilium CLI is used here only for diagnostics/status, not to install Cilium. Install it from the official Cilium CLI documentation if you want this check. The core install is Helm-based.

If you do not have the Cilium CLI:

```bash
kubectl get ds cilium -n kube-system
kubectl get deploy cilium-operator -n kube-system
kubectl get pods -n kube-system -l k8s-app=cilium
kubectl get pods -n kube-system -l name=cilium-operator
kubectl get svc -n kube-system | grep hubble
```

## 3. Deploy demo workloads

```bash
kubectl apply -f manifests/00-namespace.yaml
kubectl apply -f manifests/10-workloads.yaml
kubectl -n netpol-demo rollout status deployment/backend
kubectl -n netpol-demo get pods -o wide
```

Check baseline connectivity (before applying the policy):

```bash
kubectl -n netpol-demo exec deploy/frontend -- wget -qO- --timeout=3 http://backend
kubectl -n netpol-demo exec deploy/attacker -- wget -qO- --timeout=3 http://backend
```

Both requests should return the Nginx welcome page before policy enforcement.

## 4. Apply NetworkPolicy: default deny, then allow frontend

Apply the default-deny policy:

```bash
kubectl apply -f manifests/20-default-deny.yaml
```

Both frontend and attacker should now be blocked from reaching backend on TCP/80.

Apply the allow policy:

```bash
kubectl apply -f manifests/30-allow-frontend.yaml
```

Test the expected results:

```bash
# Expected: SUCCESS (HTTP response / Nginx page)
kubectl -n netpol-demo exec deploy/frontend -- wget -qO- --timeout=5 http://backend

# Expected: FAILURE (timeout; policy denies ingress)
kubectl -n netpol-demo exec deploy/attacker -- wget -qO- --timeout=5 http://backend
```

The policies select backend Pods. The allow policy permits ingress only from Pods labelled `role=frontend` on TCP port 80. The default-deny policy isolates backend ingress from all other sources.

Inspect policies and endpoints:

```bash
kubectl -n netpol-demo get networkpolicy
kubectl -n netpol-demo describe networkpolicy
kubectl -n netpol-demo get pods --show-labels
```

## 5. Hubble: observe network flows

Port-forward Hubble Relay in one terminal:

```bash
kubectl -n kube-system port-forward svc/hubble-relay 4245:80
```

In another terminal, install the optional Hubble CLI following the official Hubble CLI documentation, then run:

```bash
hubble status -P
hubble observe -P --namespace netpol-demo
```

Generate traffic in the workload terminal while observing. Look for forwarded and dropped flows. Exact flow text and verdict presentation can vary by version.

If the Relay service port differs on your chart installation, check:

```bash
kubectl get svc hubble-relay -n kube-system -o yaml
```

Use the service's actual port for port-forwarding.

## 6. Hubble UI

The chart enables Hubble UI. For a simple local lab access method:

```bash
kubectl -n kube-system port-forward svc/hubble-ui 12000:80
```

Open [http://localhost:12000](http://localhost:12000).

If the service name or port differs:

```bash
kubectl get svc -n kube-system | grep hubble
kubectl describe svc hubble-ui -n kube-system
```

Port-forwarding avoids depending on a LoadBalancer implementation in k3d. An optional Cilium Ingress exercise is provided separately below.

## 7. Optional: Cilium Ingress Controller

The Helm install enables Cilium Ingress Controller in shared mode. An optional example Ingress is in `manifests/40-optional-ingress.yaml`. It routes host `backend.local` to the backend service.

The k3d load balancer maps host ports 8080 and 8443 to cluster ports 80 and 443. Add this line to the host's hosts file:

```text
127.0.0.1 backend.local
```

Apply:

```bash
kubectl apply -f manifests/40-optional-ingress.yaml
kubectl -n netpol-demo get ingress
curl -H 'Host: backend.local' http://127.0.0.1:8080/
```

If Cilium Ingress does not get an address in your environment, inspect:

```bash
kubectl get ingressclass
kubectl -n netpol-demo describe ingress backend
kubectl get svc -n kube-system | grep cilium-ingress
kubectl logs -n kube-system deploy/cilium-operator --tail=100
```

## 8. Troubleshooting

### Nodes NotReady / Cilium agents not ready

```bash
kubectl get nodes -o wide
kubectl get pods -n kube-system -o wide
kubectl get ds cilium -n kube-system
kubectl describe pods -n kube-system -l k8s-app=cilium
kubectl logs -n kube-system -l k8s-app=cilium --all-containers --tail=150
kubectl logs -n kube-system deploy/cilium-operator --tail=150
kubectl get events -n kube-system --sort-by=.lastTimestamp | tail -50
helm get values cilium -n kube-system
```

Check Docker memory, WSL kernel version, image pull errors, Cilium agent logs and Pod events. Do not repeatedly reinstall Cilium before identifying the failure.

### Operator stuck in ContainerCreating

```bash
kubectl describe pod -n kube-system -l name=cilium-operator
kubectl get events -n kube-system --sort-by=.lastTimestamp | tail -50
kubectl get pods -n kube-system -o wide
```

The operator may be waiting on scheduling, image pull, sandbox/network setup or volume setup. The Pod Events section identifies the actual reason.

### Network policy seems ineffective

- Confirm the cluster is using Cilium as its CNI.
- Confirm all Cilium agent Pods are Ready.
- Confirm test Pods have expected labels.
- Confirm policies select the backend Pods.
- Confirm traffic is generated after policy application.
- Check Hubble flow verdicts.

## 9. Cleanup

This command deletes **only** the k3d cluster named `cilium-lab`. Stop port-forward processes first.

```bash
./scripts/99-cleanup.sh
```

Or inspect and delete manually:

```bash
kubectl config get-contexts
k3d cluster list
k3d cluster delete cilium-lab
```

The cleanup script refuses to delete if k3d does not report a cluster with the exact name `cilium-lab`.

## Lab exercises

1. Confirm frontend and attacker can reach backend before policy.
2. Apply default-deny and verify both are blocked.
3. Add frontend allow policy and confirm only frontend can reach backend.
4. Change the allowed port to 8080 and explain the result.
5. Add a label to attacker that matches frontend and observe the security impact; revert it afterwards.
6. Watch Hubble while generating allowed and denied traffic.
7. Delete the demo namespace and redeploy it.
8. Enable optional ingress and test host-based routing.

## Official references

- Cilium Helm installation: https://docs.cilium.io/en/stable/installation/k8s-install-helm/
- Cilium on K3s: https://docs.cilium.io/en/stable/installation/k3s/
- Hubble: https://docs.cilium.io/en/stable/observability/hubble/
- Hubble UI: https://docs.cilium.io/en/stable/observability/hubble/hubble-ui/
- Cilium Ingress: https://docs.cilium.io/en/stable/network/servicemesh/ingress/
- Kubernetes NetworkPolicy: https://kubernetes.io/docs/concepts/services-networking/network-policies/
