# AKS Setup

## Overview

Azure Kubernetes Service (AKS) is the production compute platform. It is provisioned by the `modules/aks` module and called from `environments/prod/main.tf`.

---

## Cluster Configuration

```hcl
# environments/prod/terraform.tfvars (key values)
aks_cluster_name        = "aks-prod-public"
kubernetes_version      = "1.35.4"
aks_sku_tier            = "Standard"
aks_system_node_vm_size = "Standard_B2s_v2"
aks_system_node_count   = 2
aks_app_node_vm_size    = "Standard_B2s_v2"
aks_app_node_count      = 2
aks_service_cidr        = "172.16.0.0/16"
aks_dns_service_ip      = "172.16.0.10"
aks_pod_cidr            = "192.168.0.0/16"
```

---

## Module Files

| File | Purpose |
|---|---|
| `modules/aks/main.tf` | AKS cluster resource, node pools, network profile, addons |
| `modules/aks/identity.tf` | User-assigned managed identity for the cluster |
| `modules/aks/workload_identity.tf` | Federated credential for backend service account |
| `modules/aks/roles.tf` | RBAC role assignments (AcrPull, Key Vault Secrets User) |
| `modules/aks/outputs.tf` | Cluster name, OIDC URL, workload identity client ID |

---

## Enabled Features

| Feature | Config | Purpose |
|---|---|---|
| Azure RBAC | `azure_rbac_enabled = true` | kubectl access controlled via Azure role assignments |
| OIDC Issuer | `oidc_issuer_enabled = true` | Required for workload identity token exchange |
| Workload Identity | `workload_identity_enabled = true` | Secretless pod-to-Azure auth |
| Azure Policy | `azure_policy_enabled = true` | Gatekeeper-based policy enforcement |
| OMS Agent | `log_analytics_workspace_id` set | Container Insights for pod/node metrics |
| Maintenance Window | Sunday 00:00–05:00 | Controlled patching |

---

## Node Pool Design

### System Node Pool

- Runs only Kubernetes system components (CoreDNS, kube-proxy, metrics-server)
- `only_critical_addons_enabled = true` prevents application pods being scheduled here
- VMs: `Standard_B2s_v2` × 2
- OS disk: Managed
- Type: `VirtualMachineScaleSets`

### App Node Pool

Managed via `azurerm_kubernetes_cluster_node_pool`:

```hcl
resource "azurerm_kubernetes_cluster_node_pool" "app" {
  name                  = var.app_node_pool.name
  kubernetes_cluster_id = azurerm_kubernetes_cluster.main.id
  vm_size               = var.app_node_pool.vm_size
  node_count            = var.app_node_pool.node_count
  vnet_subnet_id        = var.vnet_subnet_id

  node_labels = {
    "workload-type" = "application"
  }
  tags = var.tags
}
```

Application pods should use:
```yaml
nodeSelector:
  workload-type: application
```

---

## Getting Cluster Credentials

```bash
az aks get-credentials \
  --name aks-prod-public \
  --resource-group rg-prod-infra \
  --overwrite-existing

# Verify
kubectl get nodes -o wide
```

---

## AKS Identity Architecture

```
AKS cluster identity: User-Assigned Managed Identity
  → Has "Network Contributor" on the subnet (for VMSS NIC creation)
  → Has "AcrPull" on acrsharedinc001 (for image pulls)

Backend workload identity: Separate User-Assigned Managed Identity
  → Has "Key Vault Secrets User" on the Key Vault
  → Federated with the backend Kubernetes Service Account
```

See [managed-identity.md](managed-identity.md) for the full OIDC chain.

---

## Upgrading Kubernetes Version

1. Check available versions:
   ```bash
   az aks get-upgrades --name aks-prod-public --resource-group rg-prod-infra
   ```
2. Update `kubernetes_version` in `environments/prod/terraform.tfvars`
3. Run the prod pipeline — Terraform plans the version upgrade
4. Review the plan: AKS performs rolling node upgrades (max surge = 1 extra node)
5. Apply — maintenance window should be observed; schedule during Sunday 00:00–05:00

---

## Outputs Used by App Pipeline

The `StoreOutputs` pipeline stage reads these Terraform outputs after prod apply and writes them to the `prod-aks-config` variable group:

| Output | Variable group key | Use |
|---|---|---|
| `aks_cluster_name` | `AKS_CLUSTER_NAME` | Helm deploy target |
| `resource_group_name` | `AKS_RESOURCE_GROUP` | az aks get-credentials |
| `backend_workload_identity_client_id` | `BACKEND_CLIENT_ID` | Service account annotation |
| `sql_server_fqdn` | `SQL_SERVER_FQDN` | App config |
| `sql_database_name` | `SQL_DATABASE_NAME` | App config |
| `key_vault_url` | `KEY_VAULT_URL` | App config |
