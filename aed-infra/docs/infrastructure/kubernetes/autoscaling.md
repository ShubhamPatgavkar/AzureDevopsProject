# AKS Autoscaling

## Node-Level Autoscaling (VMSS)

AKS node pools are backed by **Azure Virtual Machine Scale Sets (VMSS)**. The cluster autoscaler can add or remove nodes within configured min/max bounds when pods cannot be scheduled (scale out) or nodes are underutilized (scale in).

### Current Configuration

| Node Pool | Min nodes | Max nodes | VM size |
|---|---|---|---|
| System | 2 | 2 (fixed) | `Standard_B2s_v2` |
| App | 2 | Configurable | `Standard_B2s_v2` |

The system node pool is set to a fixed count — it runs only critical Kubernetes components and should not scale down.

### Enabling Cluster Autoscaler

To enable autoscaling on the app node pool, add to the node pool configuration in `modules/aks/main.tf`:

```hcl
resource "azurerm_kubernetes_cluster_node_pool" "app" {
  ...
  auto_scaling_enabled = true
  min_count            = 2
  max_count            = 10
  node_count           = null  # managed by autoscaler when enabled
}
```

And on the cluster resource:

```hcl
resource "azurerm_kubernetes_cluster" "main" {
  ...
  auto_scaler_profile {
    scale_down_delay_after_add       = "10m"
    scale_down_unneeded              = "10m"
    scale_down_utilization_threshold = "0.5"
    empty_bulk_delete_max            = "10"
  }
}
```

---

## Pod-Level Autoscaling

Pod-level autoscaling (HPA — Horizontal Pod Autoscaler) is managed by the **application team** in the application Helm charts, not by this infrastructure repo.

The infrastructure enables the metrics pipeline that HPA depends on:

| Component | Configured by |
|---|---|
| Metrics Server | Installed automatically by AKS |
| Container Insights | `modules/monitoring` (OMS Agent enabled) |
| Custom metrics (KEDA) | App team — not in this repo |

### Standard HPA (app team responsibility)

```yaml
# Example — managed by app Helm chart
apiVersion: autoscaling/v2
kind: HorizontalPodAutoscaler
metadata:
  name: backend-hpa
spec:
  scaleTargetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: backend
  minReplicas: 2
  maxReplicas: 10
  metrics:
  - type: Resource
    resource:
      name: cpu
      target:
        type: Utilization
        averageUtilization: 70
```

---

## Monitoring Autoscaling Events

Cluster autoscaler events are logged to Log Analytics via the `cluster-autoscaler` diagnostic category (enabled in `modules/monitoring/diagnostic-settings.tf`):

```kql
AzureDiagnostics
| where Category == "cluster-autoscaler"
| project TimeGenerated, log_s
| order by TimeGenerated desc
```

Node scale events also appear in Azure Monitor metrics:
- `cluster_autoscaler_nodes_count` — current node count
- `cluster_autoscaler_unschedulable_pods_count` — pods waiting for scale-out

---

## Upgrade Surge

During Kubernetes version upgrades, node pools use:

```hcl
upgrade_settings {
  max_surge = "1"
}
```

This means AKS provisions **one extra node** before draining an old node, ensuring pods always have somewhere to reschedule. Total capacity temporarily increases by one VM per pool during upgrades.
