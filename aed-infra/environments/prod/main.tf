# ══════════════════════════════════════════════
# Resource Group
# ══════════════════════════════════════════════
resource "azurerm_resource_group" "main" {
  name     = var.resource_group_name
  location = var.location
  tags     = local.common_tags
}

# ══════════════════════════════════════════════
# Log Analytics Workspace
# ══════════════════════════════════════════════
resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-${var.project_name}-${var.environment}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = "PerGB2018"
  retention_in_days   = var.log_analytics_retention_days
  daily_quota_gb      = var.log_analytics_daily_quota_gb == -1 ? null : var.log_analytics_daily_quota_gb
  tags                = local.common_tags
}

# ══════════════════════════════════════════════
# Application Insights
# ══════════════════════════════════════════════
resource "azurerm_application_insights" "main" {
  name                = "appi-${var.project_name}-${var.environment}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  workspace_id        = azurerm_log_analytics_workspace.main.id
  application_type    = "web"
  tags                = local.common_tags
}

# ══════════════════════════════════════════════
# Module: Networking
# ══════════════════════════════════════════════
module "networking" {
  source = "../../modules/networking"

  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  vnet_name           = local.vnet_config.name
  vnet_address_space  = local.vnet_config.address_space
  subnets             = local.subnets
  tags                = local.common_tags
}

# ══════════════════════════════════════════════
# Module: Private DNS Zone (SQL only)
# ══════════════════════════════════════════════
module "dns" {
  source = "../../modules/private-dns"

  resource_group_name = azurerm_resource_group.main.name
  vnet_id             = module.networking.vnet_id

  dns_zones = [
    "privatelink.database.windows.net"
  ]

  tags = local.common_tags
}

# ══════════════════════════════════════════════
# Module: AKS Cluster (Private)
# ══════════════════════════════════════════════
module "aks" {
  source = "../../modules/aks"

  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  cluster_name        = var.aks_cluster_name
  kubernetes_version  = var.kubernetes_version
  sku_tier            = var.aks_sku_tier

  # Networking
  vnet_subnet_id = module.networking.subnet_ids["aks"]
  service_cidr   = var.aks_service_cidr
  dns_service_ip = var.aks_dns_service_ip
  pod_cidr       = var.aks_pod_cidr

  # System node pool
  system_node_pool = {
    name            = "system"
    vm_size         = var.aks_system_node_vm_size
    node_count      = var.aks_system_node_count
    os_disk_size_gb = 128
    os_disk_type    = "Managed"
    max_pods        = 50
    zones           = ["1", "2", "3"]
  }

  # Additional node pools          
  additional_node_pools = local.aks_node_pools

  # Integrations
  acr_id                     = data.azurerm_container_registry.acr.id
  key_vault_id               = data.azurerm_key_vault.kv.id  
  log_analytics_workspace_id =  azurerm_log_analytics_workspace.main.id 
  tenant_id                  = data.  azurerm_client_config.current.tenant_id

  # Workload Identity
  backend_namespace            = var.backend_namespace 
  backend_service_account_name = var.backend_service_account_name 

  # for ADO pipeline deployments
  ado_wif_client_id    = var.ado_wif_client_id  
  ado_wif_principal_id = var.ado_wif_principal_id

  tags = local.common_tags
}


# ══════════════════════════════════════════════
# Module: SQL Server + Database
# ══════════════════════════════════════════════
module "sql" {
  source = "../../modules/sql"

  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location

  server_name         = local.sql_config.server_name
  administrator_login = local.sql_config.administrator_login
  database_name       = local.sql_config.database.name
  max_size_gb         = local.sql_config.database.max_size_gb
  sku_name            = local.sql_config.database.sku_name
  key_vault_id        = data.azurerm_key_vault.kv.id

  tags = local.common_tags
}

# ══════════════════════════════════════════════
# Module: SQL Private Endpoint
# Connects SQL Server privately to 10.30.4.0/24
# ══════════════════════════════════════════════
module "sql_private_endpoint" {
  source = "../../modules/private-endpoint"

  name                           = "pe-${local.sql_config.server_name}"
  location                       = azurerm_resource_group.main.location
  resource_group_name            = azurerm_resource_group.main.name
  subnet_id                      = module.networking.subnet_ids["private_endpoints"]
  private_connection_resource_id = module.sql.server_id
  subresource_names              = ["sqlServer"]
  private_dns_zone_id            = module.dns.dns_zone_ids["privatelink.database.windows.net"]

  tags = local.common_tags

  depends_on = [module.sql, module.dns]
}


# Import blocks for pre-existing diagnostic settings (already exist in Azure outside of state)
# import {
#   to = azurerm_monitor_diagnostic_setting.sql
#   id = "${module.sql.server_id}|sql-diag"
# }

# import {
#   to = azurerm_monitor_diagnostic_setting.keyvault
#   id = "${data.azurerm_key_vault.kv.id}|keyvault-diag"
# }

# To capture metrics for sql server (logs are not available at server level)
resource "azurerm_monitor_diagnostic_setting" "sql" {
  name                       = "sql-diag"
  target_resource_id         = module.sql.server_id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_metric {
    category = "AllMetrics"
  }
}


resource "azurerm_monitor_diagnostic_setting" "keyvault" {
  name                       = "keyvault-diag"
  target_resource_id         = data.azurerm_key_vault.kv.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category = "AuditEvent"
  }

  enabled_metric {
    category = "AllMetrics"
  }
}

# ══════════════════════════════════════════════
# Diagnostic Settings — AKS
# ══════════════════════════════════════════════
resource "azurerm_monitor_diagnostic_setting" "aks" {
  name                       = "aks-diag"
  target_resource_id         = module.aks.cluster_id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log { category = "kube-apiserver" }
  enabled_log { category = "kube-controller-manager" }
  enabled_log { category = "kube-scheduler" }
  enabled_log { category = "kube-audit" }
  enabled_log { category = "kube-audit-admin" }
  enabled_log { category = "guard" }
  enabled_log { category = "cluster-autoscaler" }

  enabled_metric { category = "AllMetrics" }

  depends_on = [module.aks]
}
