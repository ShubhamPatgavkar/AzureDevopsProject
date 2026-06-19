# =============================================================================
# Resource Group Outputs
# =============================================================================
output "resource_group_name" {
  description = "Name of the resource group"
  value       = module.resource_group.resource_group_name
}

output "resource_group_id" {
  description = "ID of the resource group"
  value       = module.resource_group.resource_group_id
}

# =============================================================================
# Networking Outputs
# =============================================================================
output "vnet_id" {
  description = "ID of the virtual network"
  value       = module.network.vnet_id
}

output "vnet_name" {
  description = "Name of the virtual network"
  value       = module.network.vnet_name
}

output "subnet_ids" {
  description = "Map of subnet names to their IDs"
  value       = module.network.subnet_ids
}

output "frontend_subnet_id" {
  description = "ID of the frontend subnet"
  value       = module.network.subnet_ids["frontend"]
}

output "backend_subnet_id" {
  description = "ID of the backend subnet"
  value       = module.network.subnet_ids["backend"]
}

output "private_endpoint_subnet_id" {
  description = "ID of the private endpoint subnet"
  value       = module.network.subnet_ids["private_endpoint"]
}

# =============================================================================
# NSG Outputs
# =============================================================================
output "nsg_ids" {
  description = "Map of NSG keys to their IDs"
  value       = module.network_security_group.nsg_ids
}

output "nsg_names" {
  description = "Map of NSG keys to their names"
  value       = module.network_security_group.nsg_names
}

# =============================================================================
# Private DNS Outputs
# =============================================================================
output "private_dns_zone_ids" {
  description = "Map of DNS zone names to their IDs"
  value       = module.private_dns.dns_zone_ids
}

# =============================================================================
# App Service Plan Outputs
# =============================================================================
output "app_service_plan_id" {
  description = "ID of the App Service Plan"
  value       = module.app_service_plan.app_service_plan_id
}

# =============================================================================
# Web App Outputs
# =============================================================================
output "frontend_web_app_id" {
  description = "ID of the frontend web app"
  value       = module.frontend_web_app.web_app_id
}

output "frontend_web_app_name" {
  description = "Name of the frontend web app"
  value       = var.frontend_app_name
}

output "frontend_web_app_url" {
  description = "Default hostname of the frontend web app"
  value       = module.frontend_web_app.default_hostname
}

output "frontend_principal_id" {
  description = "Principal ID of the frontend web app managed identity"
  value       = module.frontend_web_app.principal_id
}

output "backend_web_app_id" {
  description = "ID of the backend web app"
  value       = module.backend_web_app.web_app_id
}

output "backend_web_app_name" {
  description = "Name of the backend web app"
  value       = var.backend_app_name
}

output "backend_web_app_url" {
  description = "Default hostname of the backend web app"
  value       = module.backend_web_app.default_hostname
}

output "backend_principal_id" {
  description = "Principal ID of the backend web app managed identity"
  value       = module.backend_web_app.principal_id
}

# =============================================================================
# SQL Database Outputs
# =============================================================================
output "sql_server_id" {
  description = "ID of the SQL server"
  value       = module.sql.server_id
}

output "sql_server_fqdn" {
  description = "FQDN of the SQL server"
  value       = module.sql.server_fqdn
}

output "sql_database_name" {
  description = "Name of the SQL database"
  value       = module.sql.database_name
}

output "sql_database_id" {
  description = "ID of the SQL database"
  value       = module.sql.database_id
}

# =============================================================================
# Key Vault Outputs
# =============================================================================
output "key_vault_rbac_enabled" {
  description = "Whether RBAC is enabled on Key Vault"
  value       = data.azurerm_key_vault.qa.enable_rbac_authorization
}

output "key_vault_uri" {
  description = "URI of the Key Vault"
  value       = data.azurerm_key_vault.qa.vault_uri
}

# =============================================================================
# Container Registry Outputs
# =============================================================================
output "acr_login_server" {
  description = "Login server of the Azure Container Registry"
  value       = data.azurerm_container_registry.existing.login_server
}

