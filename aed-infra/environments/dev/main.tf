data "azurerm_key_vault" "existing" {
  name                = var.key_vault_name
  resource_group_name = var.key_vault_resource_group_name
}

data "azurerm_container_registry" "existing" {
  name                = var.acr_name
  resource_group_name = var.acr_resource_group_name
}


# Get current Terraform client configuration
data "azurerm_client_config" "current" {}

# Grant Terraform SP permission to write secrets to Key Vault
# resource "azurerm_role_assignment" "terraform_keyvault_secrets_officer" {
#   scope                = data.azurerm_key_vault.existing.id
#   role_definition_name = "Key Vault Secrets Officer"
#   principal_id         = data.azurerm_client_config.current.object_id
# }


# Resource Group
module "resource_group" {
  source = "../../modules/resource-group"

  environment  = var.environment
  project_code = var.project_code
  instance     = var.instance
  location     = var.location

  tags = var.tags
}


# Networking
module "network" {
  source = "../../modules/networking"

  resource_group_name = module.resource_group.resource_group_name
  location            = var.location
  vnet_name           = var.vnet_name
  vnet_address_space  = var.vnet_address_space

  subnets = {
    frontend = {
      name           = var.frontend_subnet_name
      address_prefix = var.frontend_subnet_address_prefix
      nsg_key        = "frontend"
      delegation = {
        name = "delegation"
        service_delegation = {
          name    = "Microsoft.Web/serverFarms"
          actions = ["Microsoft.Network/virtualNetworks/subnets/action"]
        }
      }
    }

    backend = {
      name           = var.backend_subnet_name
      address_prefix = var.backend_subnet_address_prefix
      nsg_key        = "backend"
      delegation = {
        name = "delegation"
        service_delegation = {
          name    = "Microsoft.Web/serverFarms"
          actions = ["Microsoft.Network/virtualNetworks/subnets/action"]
        }
      }
    }

    private_endpoint = {
      name           = var.private_endpoint_subnet_name
      address_prefix = var.private_endpoint_subnet_address_prefix
      nsg_key        = "private_endpoint"
    }
  }

  tags = var.tags
}

module "network_security_group" {
  source = "../../modules/network-security-group"

  resource_group_name = module.resource_group.resource_group_name
  location            = var.location

  network_security_groups = {
    frontend = {
      name           = var.frontend_nsg_name
      security_rules = var.frontend_nsg_security_rules
    },
    backend = {
      name           = var.backend_nsg_name
      security_rules = var.backend_nsg_security_rules
    }
  }

  tags = var.tags

  depends_on = [module.network, module.resource_group]
}


# Private DNS Zones (centralized)
module "private_dns" {
  source = "../../modules/private-dns"

  resource_group_name = module.resource_group.resource_group_name
  vnet_id             = module.network.vnet_id

  dns_zones = var.private_dns_zones

  tags = var.tags

  depends_on = [module.network, module.resource_group, module.network_security_group]
}

# App Service Plan
module "app_service_plan" {
  source = "../../modules/app-service-plan"

  app_service_plan_name = var.app_service_plan_name
  resource_group_name   = module.resource_group.resource_group_name
  location              = var.location
  os_type               = var.app_service_os_type
  sku_name              = var.app_service_plan_sku

  worker_count = var.app_service_plan_worker_count

  tags = var.tags

  depends_on = [module.resource_group, module.network, module.network_security_group, module.private_dns]
}

# Workspace-based monitoring for App Service logs and telemetry.
resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-${var.project_code}-${var.environment}-${var.instance}"
  location            = var.location
  resource_group_name = module.resource_group.resource_group_name
  sku                 = "PerGB2018"
  retention_in_days   = 30

  tags = var.tags

  depends_on = [module.resource_group]
}

resource "azurerm_application_insights" "main" {
  name                = "appi-${var.project_code}-${var.environment}-${var.instance}"
  location            = var.location
  resource_group_name = module.resource_group.resource_group_name
  workspace_id        = azurerm_log_analytics_workspace.main.id
  application_type    = "web"

  tags = var.tags

  depends_on = [azurerm_log_analytics_workspace.main]
}


# SQL Database
module "sql" {
  source = "../../modules/sql"

  server_name   = var.sql_server_name
  database_name = var.sql_database_name

  administrator_login = var.sql_administrator_login
  resource_group_name = module.resource_group.resource_group_name
  location            = var.location

  key_vault_id = data.azurerm_key_vault.existing.id

  sku_name    = var.sql_sku_name
  max_size_gb = var.sql_max_size_gb

  tags = var.tags

  depends_on = [module.resource_group, module.network, module.network_security_group, module.private_dns]
}



# Frontend Web App
module "frontend_web_app" {
  source = "../../modules/linux-web-app"

  web_app_name        = var.frontend_app_name
  resource_group_name = module.resource_group.resource_group_name
  location            = var.location
  app_service_plan_id = module.app_service_plan.app_service_plan_id

  https_only = var.frontend_https_only

  public_network_access_enabled = var.frontend_public_network_access_enabled
  vnet_integration_subnet_id    = module.network.subnet_ids["frontend"]

  docker_image = var.frontend_docker_image

  app_settings = merge(var.frontend_app_settings, {
    BACKEND_API_URL                       = "https://${var.backend_app_name}.azurewebsites.net"
    APPLICATIONINSIGHTS_CONNECTION_STRING = azurerm_application_insights.main.connection_string
  })

  tags = var.tags

  depends_on = [module.network, module.resource_group, module.app_service_plan, azurerm_application_insights.main]
}



# Backend Web App
module "backend_web_app" {
  source = "../../modules/linux-web-app"

  web_app_name        = var.backend_app_name
  resource_group_name = module.resource_group.resource_group_name
  location            = var.location
  app_service_plan_id = module.app_service_plan.app_service_plan_id

  https_only = var.backend_https_only

  public_network_access_enabled = var.backend_public_network_access_enabled
  vnet_integration_subnet_id    = module.network.subnet_ids["backend"]

  docker_image = var.backend_docker_image

  app_settings = merge(var.backend_app_settings, {

    # Database connection details — must match env var names read by app.py
    "DB_HOST" = module.sql.server_fqdn # private endpoint FQDN
    "DB_NAME" = module.sql.database_name

    # Key Vault URL
    "KEY_VAULT_URL" = data.azurerm_key_vault.existing.vault_uri

    # Workspace-based application telemetry
    "APPLICATIONINSIGHTS_CONNECTION_STRING" = azurerm_application_insights.main.connection_string

  })

  tags = var.tags

  depends_on = [module.network, module.resource_group, module.app_service_plan, module.sql, azurerm_application_insights.main]

}

resource "azurerm_monitor_diagnostic_setting" "frontend_web_app" {
  name                       = "diag-frontend-${var.environment}"
  target_resource_id         = module.frontend_web_app.web_app_id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log { category = "AppServiceHTTPLogs" }
  enabled_log { category = "AppServiceConsoleLogs" }
  enabled_log { category = "AppServiceAppLogs" }
  enabled_log { category = "AppServiceAuditLogs" }
  enabled_log { category = "AppServiceIPSecAuditLogs" }
  enabled_log { category = "AppServicePlatformLogs" }

  depends_on = [module.frontend_web_app, azurerm_log_analytics_workspace.main]
}

resource "azurerm_monitor_diagnostic_setting" "backend_web_app" {
  name                       = "diag-backend-${var.environment}"
  target_resource_id         = module.backend_web_app.web_app_id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log { category = "AppServiceHTTPLogs" }
  enabled_log { category = "AppServiceConsoleLogs" }
  enabled_log { category = "AppServiceAppLogs" }
  enabled_log { category = "AppServiceAuditLogs" }
  enabled_log { category = "AppServiceIPSecAuditLogs" }
  enabled_log { category = "AppServicePlatformLogs" }

  depends_on = [module.backend_web_app, azurerm_log_analytics_workspace.main]
}

# Backend Private Endpoint
module "backend_private_endpoint" {
  source = "../../modules/private-endpoint"

  name                = "${var.backend_app_name}-pe"
  resource_group_name = module.resource_group.resource_group_name
  location            = var.location
  subnet_id           = module.network.subnet_ids["private_endpoint"]

  private_connection_resource_id = module.backend_web_app.web_app_id
  subresource_names              = ["sites"]
  private_dns_zone_id            = module.private_dns.dns_zone_ids["privatelink.azurewebsites.net"]

  tags = var.tags

  depends_on = [module.backend_web_app, module.network, module.resource_group, module.network_security_group, module.private_dns]
}

# SQL Private Endpoint
module "sql_private_endpoint" {
  source = "../../modules/private-endpoint"

  name                = var.sql_server_name
  resource_group_name = module.resource_group.resource_group_name
  location            = var.location
  subnet_id           = module.network.subnet_ids["private_endpoint"]

  private_connection_resource_id = module.sql.server_id
  subresource_names              = ["sqlServer"]
  private_dns_zone_id            = module.private_dns.dns_zone_ids["privatelink.database.windows.net"]

  tags = var.tags

  depends_on = [module.sql, module.network, module.resource_group, module.network_security_group, module.private_dns]
}


# Role Assignments
resource "azurerm_role_assignment" "frontend_acr_pull" {
  scope                = data.azurerm_container_registry.existing.id
  role_definition_name = "AcrPull"
  principal_id         = module.frontend_web_app.principal_id

  depends_on = [module.frontend_web_app]
}

resource "azurerm_role_assignment" "backend_acr_pull" {
  scope                = data.azurerm_container_registry.existing.id
  role_definition_name = "AcrPull"
  principal_id         = module.backend_web_app.principal_id

  depends_on = [module.backend_web_app]
}

# # Key Vault access for backend app
# resource "azurerm_key_vault_access_policy" "backend_app" {
#   key_vault_id = data.azurerm_key_vault.existing.id
#   tenant_id    = module.backend_web_app.identity_tenant_id
#   object_id    = module.backend_web_app.principal_id

#   secret_permissions = [
#     "Get",
#     "List"
#   ]
# }




# Key Vault Secrets User role for backend app (Modern approach)
resource "azurerm_role_assignment" "backend_keyvault_secrets_user" {
  scope                = data.azurerm_key_vault.existing.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = module.backend_web_app.principal_id

  depends_on = [module.backend_web_app]
}

# Website Contributor for the ADO pipeline SPN — allows az webapp config container set
# and az webapp restart without needing manually granted permissions.
resource "azurerm_role_assignment" "pipeline_spn_website_contributor" {
  scope                = module.resource_group.resource_group_id
  role_definition_name = "Website Contributor"
  principal_id         = var.pipeline_spn_object_id

  depends_on = [module.resource_group]
}

