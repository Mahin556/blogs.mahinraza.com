---
title: "Monitoring Kubernetes Cluster with Metrics Server"
description: "Monitoring Kubernetes node, Pod, and container CPU/memory usage with Metrics Server and kubectl top complete with CKA-style challenges, solutions, and troubleshooting tips."
date: 2026-12-18
category: "Kubernetes & Containers"
tags:
  - Kubernetes
  - Containers
  - Monitoring
  - Metrics Server
  - Observability
  - CKA
  - kubectl
  - DevOps
draft: false
---

The Kubernetes **Resource Metrics API** (`metrics.k8s.io/v1beta1`) provides real-time, point-in-time CPU and memory usage metrics for nodes, Pods, and individual containers.

It does not store metrics persistently or provide historical data. Instead, it keeps metrics in memory and is designed to be lightweight and efficient, making it suitable for small to medium-sized Kubernetes clusters.

For long-term metrics storage, historical analysis, and advanced monitoring, use a full-featured monitoring solution such as **Prometheus**.

The Resource Metrics API powers two important Kubernetes features:
- `kubectl top` – Displays the current CPU and memory usage of nodes and Pods.
- **Horizontal Pod Autoscaler (HPA)** – Uses resource metrics to automatically scale workloads based on CPU and memory utilization.

> **Hands-On Practice:** Want to try everything in this guide on a live Kubernetes cluster? Launch the interactive Killercoda lab — [Monitoring Kubernetes Nodes, Pods, and Containers with Metrics Server](https://killercoda.com/mahinraza/course/kubernetes/monitoring-kubernetes-nodes-pods-and-containers-with-metrics-server) — and practice directly in your browser.

If you run `kubectl top nodes` before Metrics Server finishes booting and completing its first 15-second scrape cycle, Kubernetes returns an error:

```text
root@controlplane:~$ kubectl top nodes
error: Metrics API not available
```

Verify that the `metrics-server` Pod in `kube-system` is `1/1 Running` and that the aggregated `v1beta1.metrics.k8s.io` API service reports `AVAILABLE: True`:

```bash
# Check kube-system Pods (confirm metrics-server is 1/1 Running)
kubectl get po -n kube-system

# Confirm the Metrics API is registered and available
kubectl get apiservice v1beta1.metrics.k8s.io
```

Example output once Metrics Server is ready:

```text
NAME                                   READY   STATUS    RESTARTS      AGE
cilium-dvb5n                           1/1     Running   2 (18m ago)   11d
cilium-envoy-q88nx                     1/1     Running   1 (18m ago)   11d
cilium-envoy-v249k                     1/1     Running   2 (18m ago)   11d
cilium-operator-95cb869cd-w787h        1/1     Running   5 (18m ago)   11d
cilium-qqwbj                           1/1     Running   1 (18m ago)   11d
coredns-854c976c6-fjhtn                1/1     Running   1 (18m ago)   11d
coredns-854c976c6-s6jjg                1/1     Running   1 (18m ago)   11d
etcd-controlplane                      1/1     Running   2 (18m ago)   11d
kube-apiserver-controlplane            1/1     Running   2 (18m ago)   11d
kube-controller-manager-controlplane   1/1     Running   4 (18m ago)   11d
kube-scheduler-controlplane            1/1     Running   4 (18m ago)   11d
metrics-server-5474c98668-xk4nz        1/1     Running   0             51s
```

Re-running `kubectl top nodes` now returns live cluster-wide resource metrics:

```bash
kubectl top nodes
```

```text
NAME           CPU(cores)   CPU(%)   MEMORY(bytes)   MEMORY(%)
controlplane   223m         22%      1501Mi          69%
node01         537m         53%      954Mi           52%
```

---

## Inspecting Node Resource Usage (`kubectl top node`)

To check live CPU and memory consumption for a specific node such as `controlplane` pass the node name directly to `kubectl top node` (or `k top no`):

```bash
k top no controlplane
```

The output looks similar to the following:

```text
NAME           CPU(cores)   CPU%   MEMORY(bytes)   MEMORY%
controlplane   781m         78%    1238Mi          65%
```

### How to Read `kubectl top node` Columns

| Column | Example | Meaning |
| :--- | :--- | :--- |
| **`CPU(cores)`** | `781m` | Current CPU usage in **millicores** (`1000m = 1 vCPU` core, so `781m` ≈ `0.78` cores) |
| **`CPU%`** | `78%` | Percentage of the node's **Allocatable** CPU currently in use |
| **`MEMORY(bytes)`** | `1238Mi` | Current **working-set memory** in mebibytes (`Mi`)—the active memory Linux cannot easily reclaim |
| **`MEMORY%`** | `65%` | Percentage of the node's **Allocatable** memory currently in use |

---

## Inspecting Pod & Container Metrics (`kubectl top pod`)

Beyond node-level totals, `kubectl top pod` (`k top po`) lets you drill down into individual Pods in a Namespace and even inspect each container inside a **multi-container Pod** (such as application + sidecar Pods) using the **`--containers`** flag.

```bash
# Show CPU and memory metrics for all Pods in the default Namespace
kubectl top pod

# Show CPU and memory metrics for the Pod named emptydir-simple in the default Namespace
kubectl top pod emptydir-simple
```

Run the following command to view per-container CPU and memory usage inside the `emptydir-simple` Pod:

```bash
kubectl top po emptydir-simple --containers
```

The output breaks down usage by container (`POD` and `NAME` columns):

```text
POD               NAME         CPU(cores)   MEMORY(bytes)
emptydir-simple   container1   0m           0Mi
emptydir-simple   container2   0m           0Mi
```

---

## Sorting Pods & Containers by CPU and Memory (`--sort-by`)

When a Namespace runs dozens or hundreds of Pods, scanning unsorted output by eye is slow and error-prone. `kubectl top` includes a built-in **`--sort-by`** flag that ranks resources from **highest to lowest** by either `cpu` or `memory`.

### Sort Pods by Highest CPU Usage

```bash
k top po --sort-by=cpu
```

Example output:

```text
NAME              CPU(cores)   MEMORY(bytes)
php-apache        1m           17Mi
emptydir-simple   0m           1Mi
pod-hostpath      0m           2Mi
```

### Sort Pods by Highest Memory Usage

```bash
k top po --sort-by=memory
```

Notice how `pod-hostpath` (`2Mi`) now ranks above `emptydir-simple` (`1Mi`):

```text
NAME              CPU(cores)   MEMORY(bytes)
php-apache        1m           17Mi
pod-hostpath      0m           2Mi
emptydir-simple   0m           1Mi
```

Combine the Pod name (`php-apache`), `--containers`, and `--sort-by=memory` in a single command:

```bash
# Show container-level metrics for php-apache, sorted by memory descending
k top po php-apache --containers --sort-by=memory
```

Expected output:

```text
POD          NAME         CPU(cores)   MEMORY(bytes)
php-apache   php-apache   1m           17Mi
```

---

## Bonus: Essential `kubectl top` Cheat Sheet for CKA & Production

Keep these high-value `kubectl top` flags handy for CKA exam tasks and live incident triage:

| Task | Command |
| :--- | :--- |
| **Top Pods across all Namespaces by memory** | `kubectl top po -A --sort-by=memory` |
| **Filter Pods by label selector & sort by CPU** | `kubectl top po -l app=web --sort-by=cpu` |
| **Include total resource sum at the bottom** | `kubectl top po -n kube-system --sum` |
| **Extract only the #1 highest-CPU Pod name (CKA tip)** | `kubectl top po -n default --sort-by=cpu --no-headers \| head -n 1 \| awk '{print $1}'` |
| **Sort cluster nodes by memory pressure** | `kubectl top no --sort-by=memory` |

---

## Quick Troubleshooting Checklist

1. **`error: Metrics API not available`:** Metrics Server is either not installed or its `APIService` is not ready. Check `kubectl get apiservice v1beta1.metrics.k8s.io` and `kubectl logs -n kube-system deploy/metrics-server`.
2. **`error: metrics not available yet`:** Metrics Server is running, but it hasn't completed its first 15-second scrape cycle yet (or a brand-new Pod just started). Wait `15–30` seconds and retry.
3. **`metrics-server` stuck at `0/1 Running` on local/lab clusters:** On `kubeadm`, `kind`, or homelab clusters with self-signed kubelet certificates lacking IP SANs (`x509: cannot validate certificate`), add `--kubelet-insecure-tls` to the `metrics-server` Deployment args for lab testing (or enable `serverTLSBootstrap: true` in production).

---

## Key Takeaways

1. **Metrics Server is an in-memory snapshot store:** It scrapes `kubelet` (`/metrics/resource`) every 15 seconds to power `kubectl top` and HPA—it does **not** store historical time-series metrics like Prometheus.
2. **Wait for the first scrape cycle:** Immediately after installing Metrics Server (or launching a new Pod), `kubectl top` will briefly report unavailable metrics until the next scrape completes.
3. **Drill down with `--containers` and rank with `--sort-by`:** Combining `--containers` with `--sort-by=cpu` or `--sort-by=memory` is the fastest way to isolate noisy containers or sidecars during troubleshooting and CKA exam scenarios.

---

## References & Further Reading

1. **[Resource Metrics Pipeline (Kubernetes Official Docs)](https://kubernetes.io/docs/tasks/debug/debug-cluster/resource-metrics-pipeline/)** — Architecture of `cAdvisor`, `kubelet` `/metrics/resource`, Metrics Server, and `metrics.k8s.io`.
2. **[`kubectl top` Reference Documentation](https://kubernetes.io/docs/reference/kubectl/generated/kubectl_top/)** — Complete CLI syntax and flags for `kubectl top node` and `kubectl top pod`.
3. **[Kubernetes Metrics Server Repository](https://github.com/kubernetes-sigs/metrics-server)** — Official manifests, configuration flags, and scaling guidelines.
