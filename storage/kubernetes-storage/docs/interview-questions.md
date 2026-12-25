# Kubernetes storage interview questions

## Fundamentals

1. What is the difference between a Volume, PV and PVC?
2. Why does Kubernetes separate a PVC request from a PV resource?
3. What is a StorageClass?
4. Compare static and dynamic provisioning.
5. What happens to a Pod's `emptyDir` when the Pod is removed?
6. Explain the PV/PVC binding lifecycle.
7. What is the difference between `Filesystem` and `Block` volume modes?
8. Explain RWO, ROX, RWX and RWOP. Why is RWO not always equivalent to one Pod?
9. What are PV reclaim policies? Explain Retain and Delete.
10. What is `volumeBindingMode` and why is `WaitForFirstConsumer` useful?

## CSI and operations

11. What problem does CSI solve?
12. What are the responsibilities of CSI controller and node services?
13. What do the external-provisioner and external-attacher sidecars do?
14. How would you troubleshoot a PVC stuck in Pending?
15. How would you troubleshoot a Pod stuck in ContainerCreating due to a mount error?
16. How do volume expansion and filesystem resize work?
17. What is a VolumeSnapshot and what components are required?
18. Why might a StorageClass exist even when no CSIDriver object exists?

## Scenarios

19. A PVC is Pending although a PV exists. Which fields and events do you compare?
20. A PVC was deleted and its PV is Released. How do you recover safely with Retain?
21. A StatefulSet needs a separate disk per replica. Which Kubernetes feature would you use?
22. An application needs concurrent read-write access from multiple nodes. What backend and access mode would you evaluate?
23. A workload is rescheduled to another node and loses access to local storage. What does this reveal about the storage design?
24. A team requests RWX from a driver that only supports RWO. What would you change and why?
25. How would you design production storage for durability, availability, backups, encryption, performance and disaster recovery?

## Strong answer checklist

A good answer identifies the Kubernetes API objects, explains the control-plane and node-side sequence, checks driver/backend capability rather than assuming access-mode semantics, and includes relevant `kubectl describe` Events and logs.
