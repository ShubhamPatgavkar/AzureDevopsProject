# ──────────────────────────────────────────────
# Resource Group
# ──────────────────────────────────────────────
output "resource_group_name" {
  description = "Name of the resource group"
  value       = azurerm_resource_group.main.name
}

output "resource_group_location" {
  description = "Location of the resource group"
  value       = azurerm_resource_group.main.location
}

# ──────────────────────────────────────────────
# Networking
# ──────────────────────────────────────────────
output "vnet_id" {
  description = "VNet ID"
  value       = module.networking.vnet_id
}

output "vnet_name" {
  description = "VNet name"
  value       = module.networking.vnet_name
}

output "subnet_ids" {
  description = "Map of subnet name to subnet ID"
  value       = module.networking.subnet_ids
}

# ──────────────────────────────────────────────
# AKS
# ──────────────────────────────────────────────
output "aks_cluster_id" {
  description = "AKS cluster resource ID"
  value       = module.aks.cluster_id
}

output "aks_cluster_name" {
  description = "AKS cluster name"
  value       = module.aks.cluster_name
}

output "aks_cluster_fqdn" {
  description = "AKS public FQDN"
  value       = module.aks.cluster_fqdn
}

output "aks_kubelet_identity_object_id" {
  description = "Kubelet managed identity object ID"
  value       = module.aks.kubelet_identity_object_id
}

output "aks_oidc_issuer_url" {
  description = "OIDC issuer URL for workload identity"
  value       = module.aks.oidc_issuer_url
}

# ──────────────────────────────────────────────
# Workload Identity (for Helm / Azure DevOps pipeline)
# ──────────────────────────────────────────────
output "backend_workload_identity_client_id" {
  description = "Pass this to Helm for ServiceAccount annotation"
  value       = module.aks.backend_workload_identity_client_id
}

output "key_vault_url" {
  description = "Key Vault URL — set as env var KEY_VAULT_URL in Helm"
  value       = data.azurerm_key_vault.kv.vault_uri
}

output "acr_login_server" {
  description = "ACR login server for Helm chart images"
  value       = data.azurerm_container_registry.acr.login_server
}


# ──────────────────────────────────────────────
# SQL
# ──────────────────────────────────────────────
output "sql_server_id" {
  description = "SQL Server resource ID"
  value       = module.sql.server_id
}

output "sql_server_name" {
  description = "SQL Server name"
  value       = module.sql.server_name
}

output "sql_server_fqdn" {
  description = "SQL Server FQDN"
  value       = module.sql.server_fqdn
}

output "sql_database_id" {
  description = "SQL database resource ID"
  value       = module.sql.database_id
}

output "sql_database_name" {
  description = "SQL database name"
  value       = module.sql.database_name
}

# ──────────────────────────────────────────────
# SQL Private Endpoint
# ──────────────────────────────────────────────
output "sql_private_endpoint_ip" {
  description = "Private endpoint IP for SQL"
  value       = module.sql_private_endpoint.private_endpoint_ip
}

# ──────────────────────────────────────────────
# DNS
# ──────────────────────────────────────────────
output "private_dns_zone_ids" {
  description = "Map of private DNS zone IDs"
  value       = module.dns.dns_zone_ids
}

# ──────────────────────────────────────────────
# Post-deployment commands
# ──────────────────────────────────────────────
output "kubectl_config_command" {
  description = "Command to configure kubectl via jump server"
  value       = "az aks get-credentials --resource-group ${azurerm_resource_group.main.name} --name ${module.aks.cluster_name} --overwrite-existing"
}

# ──────────────────────────────────────────────
# Application Insights
# ──────────────────────────────────────────────
output "app_insights_connection_string" {
  description = "Application Insights connection string for backend app"
  value       = azurerm_application_insights.main.connection_string
  sensitive   = true
}

output "log_analytics_workspace_id" {
  description = "Log Analytics Workspace resource ID"
  value       = azurerm_log_analytics_workspace.main.id
}