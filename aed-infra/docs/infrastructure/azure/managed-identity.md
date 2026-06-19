# Managed Identity and Workload Identity

## Overview

This project uses **User-Assigned Managed Identities** with **OIDC Workload Identity Federation** so that AKS pods can authenticate to Azure services (Key Vault, SQL via Managed Identity) without any secrets or credentials stored in the cluster.

---

## The OIDC Workload Identity Chain

```mermaid
sequenceDiagram
    participant Pod as Backend Pod
    participant KSA as Kubernetes Service Account<br/>(annotated with client-id)
    participant OIDC as AKS OIDC Issuer
    participant AAD as Entra ID
    participant MI as User-Assigned<br/>Managed Identity
    participant KV as Key Vault

    Pod->>KSA: Requests projected token
    KSA->>OIDC: Token issued by AKS OIDC issuer
    Pod->>AAD: Exchange token (subject = system:serviceaccount:backend:backend-sa)
    AAD->>MI: Validates federated credential subject matches
    MI->>KV: Key Vault Secrets User role
    KV->>Pod: Returns secret value
```

---

## Terraform Resources

All managed in `modules/aks/`:

### `identity.tf` — AKS Cluster Identity

```hcl
resource "azurerm_user_assigned_identity" "aks" {
  name                = "id-${var.cluster_name}"
  resource_group_name = var.resource_group_name
  location            = var.location
}
```

This identity is the AKS cluster's own identity (used for VMSS operations, subnet NIC creation, etc.). **Separate** from the workload identity below.

### `workload_identity.tf` — Backend Service Identity

```hcl
resource "azurerm_user_assigned_identity" "backend" {
  name                = "id-backend-${var.environment}"
  resource_group_name = var.resource_group_name
  location            = var.location
}

resource "azurerm_federated_identity_credential" "backend" {
  name                = "backend-federated-credential"
  resource_group_name = var.resource_group_name
  parent_id           = azurerm_user_assigned_identity.backend.id
  audience            = ["api://AzureADTokenExchange"]
  issuer              = azurerm_kubernetes_cluster.main.oidc_issuer_url
  subject             = "system:serviceaccount:${var.backend_namespace}:${var.backend_service_account_name}"
}
```

**Critical:** The `subject` field must exactly match the Kubernetes Service Account in the format `system:serviceaccount:<namespace>:<sa-name>`. The values come from `terraform.tfvars`:

```hcl
backend_namespace            = "backend"
backend_service_account_name = "backend-sa"
```

### `roles.tf` — Role Assignments

```hcl
# Backend Managed Identity → Key Vault
resource "azurerm_role_assignment" "backend_kv" {
  scope                = var.key_vault_id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_user_assigned_identity.backend.principal_id
}

# AKS cluster identity → ACR (for image pulls)
resource "azurerm_role_assignment" "acr_pull" {
  scope                = var.acr_id
  role_definition_name = "AcrPull"
  principal_id         = azurerm_kubernetes_cluster.main.kubelet_identity[0].object_id
}
```

---

## Application Side Configuration

The application team must configure the Kubernetes Service Account with the workload identity annotation. The client ID comes from the `BACKEND_CLIENT_ID` variable in `prod-aks-config` (populated by the StoreOutputs pipeline stage):

```yaml
# Kubernetes Service Account (managed by app Helm chart)
apiVersion: v1
kind: ServiceAccount
metadata:
  name: backend-sa
  namespace: backend
  annotations:
    azure.workload.identity/client-id: "<BACKEND_CLIENT_ID>"
```

The pod must also have the label:

```yaml
metadata:
  labels:
    azure.workload.identity/use: "true"
```

---

## ADO Pipeline Authentication (WIF)

The Azure DevOps pipeline itself also uses Workload Identity Federation to authenticate to Azure — this is a separate, more modern alternative to client-secret service connections:

```hcl
# environments/prod/terraform.tfvars
ado_wif_client_id    = "e740e1b4-1c7d-4aa3-90c7-98755ed39741"
ado_wif_principal_id = "ae7a6866-07c7-403a-934a-060ad3363590"
```

This represents the `CloudForgeX-azure-enterprise-devops-platform` application registered in Entra ID, configured to trust Azure DevOps as an OIDC issuer. When the pipeline runs, ADO issues a short-lived token that Azure validates — no client secret required.

---

## Debugging Workload Identity

```bash
# Check the managed identity exists
az identity show \
  --name id-backend-prod \
  --resource-group rg-prod-infra

# Check the federated credential
az identity federated-credential list \
  --identity-name id-backend-prod \
  --resource-group rg-prod-infra

# Check the role assignment
az role assignment list \
  --assignee <managed-identity-principal-id> \
  --scope /subscriptions/<sub>/resourceGroups/<rg>/providers/Microsoft.KeyVault/vaults/aed-prod-key-vault

# From inside the pod — verify token is issued
kubectl exec -it <backend-pod> -n backend -- \
  curl -H "Metadata: true" \
  "http://169.254.169.254/metadata/identity/oauth2/token?api-version=2018-02-01&resource=https://vault.azure.net"
```

If the token call returns a valid JWT, the identity chain is working. If it fails with 400 or no identity found, check:
1. Pod has `azure.workload.identity/use: "true"` label
2. Service account has correct `azure.workload.identity/client-id` annotation
3. Federated credential `subject` matches exactly
