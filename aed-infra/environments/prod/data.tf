# ──────────────────────────────────────────────
# Current context
# ──────────────────────────────────────────────
data "azurerm_client_config" "current" {}

data "azurerm_subscription" "current" {}

# ──────────────────────────────────────────────
# Existing ACR (already created)
# ──────────────────────────────────────────────
data "azurerm_container_registry" "acr" {
  name                = var.existing_acr_name
  resource_group_name = var.existing_acr_resource_group
}

# ──────────────────────────────────────────────
# Existing Key Vault (already created)
# ──────────────────────────────────────────────
data "azurerm_key_vault" "kv" {
  name                = var.existing_keyvault_name
  resource_group_name = var.existing_keyvault_resource_group
}