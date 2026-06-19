# Kubernetes Architecture

## Cluster Overview

Production workloads run on Azure Kubernetes Service (AKS) with the following configuration:

| Property | Value |
|---|---|
| Cluster name | `aks-prod-public` |
| Kubernetes version | `1.35.4` |
| SKU tier | Standard (99.95% SLA) |
| Region | Central India |
| Identity type | User-Assigned Managed Identity |
| DNS prefix | `aksprodpublic` |
| Node resource group | `rg-aks-prod-public-nodes` |

---

## Node Pools

AKS uses a dual node pool design to separate system (Kubernetes infrastructure) workloads from application workloads.

```mermaid
graph TB
    subgraph Cluster["AKS: aks-prod-public"]
        subgraph SYS["System Node Pool"]
            S1["Node 1<br/>Standard_B2s_v2"]
            S2["Node 2<br/>Standard_B2s_v2"]
        end
        subgraph APP["App Node Pool<br/>label: workload-type=application"]
            A1["Node 1<br/>Standard_B2s_v2"]
            A2["Node 2<br/>Standard_B2s_v2"]
        end
    end

    K8S_SYS["kube-system pods<br/>CoreDNS, kube-proxy,<br/>metrics-server"] --> SYS
    K8S_APP["Application pods<br/>frontend, backend"] --> APP
```

### System Node Pool

| Property | Value |
|---|---|
| Name | (defined in `system_node_pool.name` variable) |
| VM size | `Standard_B2s_v2` |
| Count | 2 |
| OS disk | Managed (Ephemeral preferred) |
| Max pods per node | Configured via `max_pods` variable |
| Critical addons only | `true` — only Kubernetes system components scheduled here |
| Upgrade max surge | 1 node |
| Labels | `nodepool-type=system`, `nodepoolos=linux` |
| Zones | 1, 2, 3 |

### App Node Pool

| Property | Value |
|---|---|
| VM size | `Standard_B2s_v2` |
| Count | 2 |
| Label | `workload-type=application` |
| Zone | 1 |
| Type | `VirtualMachineScaleSets` |

Application pods should use a `nodeSelector` targeting `workload-type: application` to ensure they land on the app pool, not the system pool.

---

## Network Configuration

| Setting | Value |
|---|---|
| Network plugin | Azure CNI Overlay |
| Network policy | Calico |
| Pod CIDR | `192.168.0.0/16` |
| Service CIDR | `172.16.0.0/16` |
| DNS service IP | `172.16.0.10` |

**Azure CNI Overlay** provides IP address scalability — pods get IPs from the overlay network, not the VNet CIDR, allowing thousands of pods without exhausting VNet address space. **Calico** enforces NetworkPolicies between pods for east-west traffic control.

---

## Authentication and RBAC

### Azure AD RBAC Integration

```hcl
azure_active_directory_role_based_access_control {
  azure_rbac_enabled = true
  tenant_id          = var.tenant_id
}
```

Azure RBAC controls both kubectl access and Azure resource management. Cluster permissions are granted via Azure role assignments:
- **Azure Kubernetes Service Cluster Admin Role** — full cluster access
- **Azure Kubernetes Service Cluster User Role** — kubeconfig retrieval only

### OIDC Workload Identity

AKS has both OIDC issuer and workload identity enabled:

```
oidc_issuer_enabled       = true
workload_identity_enabled = true
```

This allows Kubernetes pods to authenticate to Azure services (Key Vault, SQL via Managed Identity) without storing any credentials. See [../azure/managed-identity.md](../azure/managed-identity.md) for the full chain.

---

## Enabled Add-ons and Features

| Feature | Status | Purpose |
|---|---|---|
| OMS Agent (Container Insights) | Enabled | Log Analytics integration for pod/node metrics |
| Azure Policy | Enabled (`azure_policy_enabled = true`) | Policy enforcement at pod level |
| OIDC Issuer | Enabled | Workload Identity token exchange |
| Workload Identity | Enabled | Kubernetes SA → Managed Identity federation |
| Maintenance Window | Sunday 00:00–05:00 | Controlled patching window |

---

## Maintenance and Upgrades

A maintenance window is configured to restrict when AKS applies automatic OS or Kubernetes patches:

```
Allowed: Sunday, hours 0–4 UTC
```

Kubernetes version upgrades (`kubernetes_version`) are managed via Terraform — changing the version triggers a rolling upgrade of nodes. `max_surge = 1` means AKS provisions one extra node during an upgrade to avoid pod disruption.

---

## Container Image Flow

```
Azure DevOps Pipeline
    → Build and push image to ACR (app pipeline, separate repo)
    → acrsharedinc001.azurecr.io/aed-frontend:<tag>
    → acrsharedinc001.azurecr.io/aed-backend:<tag>

AKS pulls image:
    → AKS Managed Identity has AcrPull role on acrsharedinc001
    → No imagePullSecrets required
    → Image pulled over Azure backbone (no public internet)
```

---

## Resource Hierarchy

```
Azure Subscription
└── rg-prod-infra (managed by Terraform)
    ├── aks-prod-public (AKS cluster)
    │   └── rg-aks-prod-public-nodes (node resource group, managed by AKS)
    │       ├── VMSS — system node pool
    │       ├── VMSS — app node pool
    │       ├── Load balancer (Standard)
    │       └── Public IP (outbound)
    ├── User-assigned Managed Identity (for AKS + workload identity)
    └── ... (SQL, networking, monitoring)
```
