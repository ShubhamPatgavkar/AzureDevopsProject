# RBAC (Role-Based Access Control)

This document covers both Azure RBAC and Kubernetes RBAC used in this project.

---

## Azure RBAC

### Service Principal (ADO Pipeline)

The ADO service connection (`dev-az-connection`) uses a service principal with:

| Role | Scope | Purpose |
|---|---|---|
| `Contributor` | Subscription or resource group | Create/modify Azure resources |
| `Key Vault Secrets Officer` | `aed-prod-key-vault` | Write secrets (SQL password, connection strings) |
| `Storage Blob Data Contributor` | `staedptfstateinc001` | Read/write Terraform state |

The SPN uses Workload Identity Federation — it authenticates via OIDC token exchange with no stored client secret.

### AKS Managed Identity

The AKS cluster uses a system-assigned managed identity for:

| Role | Scope | Purpose |
|---|---|---|
| `Network Contributor` | VNet resource group | Manage network interfaces for nodes |
| `AcrPull` | `acrsharedinc001` | Pull container images |

Defined in `modules/aks/roles.tf`.

### Workload Identity (Pod → Key Vault)

The user-assigned managed identity created in `modules/aks/identity.tf`:

| Role | Scope | Purpose |
|---|---|---|
| `Key Vault Secrets User` | `aed-prod-key-vault` | Read secrets from Key Vault |

This identity is used only by the `backend-sa` Kubernetes service account in the `backend` namespace.

### App Service Managed Identity (Dev/QA)

| Role | Scope | Purpose |
|---|---|---|
| `Key Vault Secrets User` | `aed-prod-key-vault` | Read secrets |

---

## Kubernetes RBAC

The AKS cluster uses **Azure RBAC** for Kubernetes (not local Kubernetes RBAC). This means Kubernetes access is controlled via Azure role assignments, not `ClusterRoleBinding` resources.

### AKS Azure RBAC Roles

| Role | Kubernetes Permission |
|---|---|
| `Azure Kubernetes Service RBAC Cluster Admin` | Full cluster admin |
| `Azure Kubernetes Service RBAC Admin` | Namespace admin |
| `Azure Kubernetes Service RBAC Writer` | Deploy and manage workloads |
| `Azure Kubernetes Service RBAC Reader` | Read-only view |

**To get cluster credentials:**
```bash
# Admin access (requires AKS RBAC Cluster Admin role)
az aks get-credentials \
  --name aks-prod-public \
  --resource-group rg-prod-infra \
  --admin

# User access (uses your Azure AD identity)
az aks get-credentials \
  --name aks-prod-public \
  --resource-group rg-prod-infra
```

**To assign Kubernetes access to a user:**
```bash
az role assignment create \
  --assignee <user-object-id-or-email> \
  --role "Azure Kubernetes Service RBAC Writer" \
  --scope /subscriptions/<sub-id>/resourceGroups/rg-prod-infra/providers/Microsoft.ContainerService/managedClusters/aks-prod-public
```

---

## Least Privilege Principles Applied

1. **Pipeline SPN**: Scoped to specific resource groups, not subscription-wide where possible
2. **Workload Identity**: Scoped to a single Key Vault, single role — pods cannot access other Azure resources
3. **AKS nodes**: Use managed identity only for ACR pull and networking — cannot access Key Vault or storage
4. **No wildcard roles**: `Owner` and `User Access Administrator` are not used by any automated identity

---

## Access Review

Azure AD Privileged Identity Management (PIM) is not currently configured. Access review is manual:

```bash
# List all role assignments in the subscription
az role assignment list \
  --subscription <subscription-id> \
  --query "[].{Principal:principalName, Role:roleDefinitionName, Scope:scope}" \
  --output table

# List Key Vault access policies / RBAC
az keyvault show \
  --name aed-prod-key-vault \
  --query "properties.accessPolicies"
```
