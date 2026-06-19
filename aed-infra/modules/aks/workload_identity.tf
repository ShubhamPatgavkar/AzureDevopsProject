# ══════════════════════════════════════════════
# Managed Identity for Backend Pods
# Backend app uses DefaultAzureCredential() → this identity
# ══════════════════════════════════════════════
resource "azurerm_user_assigned_identity" "backend_workload" {
  name                = "id-${var.cluster_name}-backend-workload"
  location            = var.location
  resource_group_name = var.resource_group_name
  tags                = var.tags
}

# ══════════════════════════════════════════════
# Federated Credential
# Links: K8s ServiceAccount ←→ Azure Managed Identity
# 
# When pod uses "backend-sa" service account in "backend" namespace,
# Azure AD issues a token for this managed identity automatically.
# DefaultAzureCredential() picks it up.
# ══════════════════════════════════════════════
resource "azurerm_federated_identity_credential" "backend" {
  name                = "fed-${var.cluster_name}-backend"
  resource_group_name = var.resource_group_name
  parent_id           = azurerm_user_assigned_identity.backend_workload.id
  audience            = ["api://AzureADTokenExchange"]
  issuer              = azurerm_kubernetes_cluster.main.oidc_issuer_url
  subject             = "system:serviceaccount:${var.backend_namespace}:${var.backend_service_account_name}"
}

# ══════════════════════════════════════════════
# RBAC: Backend identity → Key Vault access
# So DefaultAzureCredential() can fetch secrets
# ══════════════════════════════════════════════
resource "azurerm_role_assignment" "backend_kv_secrets_user" {
  scope                = var.key_vault_id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_user_assigned_identity.backend_workload.principal_id
}

resource "azurerm_role_assignment" "backend_kv_reader" {
  scope                = var.key_vault_id
  role_definition_name = "Key Vault Reader"
  principal_id         = azurerm_user_assigned_identity.backend_workload.principal_id
}