# Access Request

This document describes what access you need to work with this project and how to request it.

---

## Required Access

### Azure DevOps

| Access | Why You Need It |
|---|---|
| ADO Project member | View and trigger pipelines, download artifacts |
| `spn-credentials` variable group — Reader | See pipeline variable group exists (values are secret) |
| `prod-aks-config` variable group — Reader | View AKS outputs after pipeline run |
| ADO Environment approval (if required) | Approve prod deployments if approvals are configured |

**How to request:** Ask your team lead or the ADO project admin to add you to the project with the appropriate permissions.

### Azure Subscription

| Role | Scope | Why You Need It |
|---|---|---|
| `Reader` | Subscription | View resources in the portal |
| `Contributor` | Specific resource groups | Make changes to infrastructure (for infra engineers) |
| `Azure Kubernetes Service RBAC Reader` | AKS cluster | Run `kubectl get` commands against prod |
| `Azure Kubernetes Service RBAC Writer` | AKS cluster | Deploy workloads and manage namespaces |
| `Key Vault Secrets User` | `aed-prod-key-vault` | Read secrets (infra engineers only, when needed) |

**How to request:** Submit an access request via your organisation's IAM process, or ask an Azure subscription Owner.

### ACR Access

To pull images from `acrsharedinc001` locally:

```bash
# After getting Contributor or AcrPull role on the ACR
az acr login --name acrsharedinc001
```

---

## What You Do NOT Need

- No SQL admin credentials — SQL has no public access. Use private endpoint or connect via AKS
- No Key Vault secrets for local development — secrets are only accessed by application workloads via managed identity
- No ADO service principal secrets — pipelines use Workload Identity Federation

---

## Verifying Your Access

```bash
# Verify Azure subscription access
az account show
az resource list --resource-group rg-prod-infra --query "[].name" --output table

# Verify AKS access
az aks get-credentials --name aks-prod-public --resource-group rg-prod-infra
kubectl get nodes   # Should not show Forbidden

# Verify ACR access
az acr login --name acrsharedinc001
docker pull acrsharedinc001.azurecr.io/aed-backend:v1
```

---

## Revoking Access

When someone leaves the team:
1. Remove them from the ADO project (ADO Project Settings → Users)
2. Remove their Azure role assignments: `az role assignment delete --assignee <upn> --resource-group <rg>`
3. Remove their AKS RBAC role assignment (if assigned)
