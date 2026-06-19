# Runbook: Node Not Ready

**Severity:** Critical (Severity 0 alert fires)  
**Alert:** `alert-aks-node-not-ready-prod`  
**Environments:** Prod (AKS)

---

## Immediate Check

```bash
# Get current node status
kubectl get nodes -o wide

# Look for STATUS != Ready
NAME                              STATUS     ROLES   AGE   VERSION
aks-app-000001-vmss000000         NotReady   agent   12d   v1.35.4
aks-system-000001-vmss000000      Ready      agent   12d   v1.35.4
```

---

## Step 1 — Understand Why the Node is Not Ready

```bash
kubectl describe node <node-name>
# Look at "Conditions" section — find the condition with Status: False or Unknown
# Look at "Events" section for recent activity
```

**Common conditions and meanings:**

| Condition | Status | Meaning |
|---|---|---|
| `Ready` | `False` | Kubelet cannot contact the API server or is unhealthy |
| `Ready` | `Unknown` | Node lost contact with the control plane (network issue, VM crashed) |
| `DiskPressure` | `True` | Node disk is almost full |
| `MemoryPressure` | `True` | Node is low on memory |
| `PIDPressure` | `True` | Too many processes on the node |

---

## Step 2 — Check Azure VM Health

```bash
# Check VMSS instance health from Azure
az vmss list-instances \
  --name <vmss-name> \
  --resource-group rg-aks-prod-public-nodes \
  --query "[].{Name:name, State:provisioningState, Power:instanceView.statuses[1].code}" \
  --output table
```

If the VM is in a deallocated or failed state, AKS VMSS will automatically attempt to recreate it. Wait 5–10 minutes and re-check.

---

## Step 3 — Drain and Replace the Node

If the node is stuck in NotReady for more than 10 minutes:

```bash
# Cordon the node — prevent new pods scheduling here
kubectl cordon <node-name>

# Drain the node — move existing pods to healthy nodes
kubectl drain <node-name> \
  --ignore-daemonsets \
  --delete-emptydir-data \
  --grace-period=60

# Delete the node — AKS VMSS will automatically provision a replacement
kubectl delete node <node-name>
```

AKS will provision a new VM from the VMSS, join it to the cluster, and it will appear as Ready within 3–5 minutes.

---

## Step 4 — Verify Recovery

```bash
# All nodes should be Ready
kubectl get nodes -o wide

# Pods should be running on the new node
kubectl get pods -A -o wide | grep <new-node-name>

# Check cluster-autoscaler logs if scale-out was triggered
kubectl logs -l component=cluster-autoscaler -n kube-system --tail=50
```

---

## If All Nodes Are NotReady

This indicates a control plane connectivity issue or a mass VM failure:

1. Check Azure portal → AKS cluster → Overview for any provisioning errors
2. Check Azure Service Health for outages in the region (Central India)
3. If the cluster is stopped: `az aks start --name aks-prod-public --resource-group rg-prod-infra`
4. If the cluster itself is in a failed state, raise a support ticket with Microsoft — do not attempt to delete and recreate the cluster without a state backup

---

## Alert Reference

| Alert | Metric | Threshold | Action group |
|---|---|---|---|
| `alert-aks-node-not-ready-prod` | `kube_node_status_condition` > 0 nodes not ready | Severity 0 | `ag-critical-prod` |
