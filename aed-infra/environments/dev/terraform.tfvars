# Environment and Project Configuration
environment  = "dev"
project_code = "aedp"
instance     = "002"
location     = "Central India"



# Existing Resources
key_vault_name                = "shared-key-vault-az-001"
key_vault_resource_group_name = "rg-aedp-shared-inc-001"
acr_name                      = "acrsharedinc001"
acr_resource_group_name       = "rg-aedp-shared-inc-001"
acr_login_server              = "acrsharedinc001.azurecr.io"

# Networking
vnet_name          = "vnet-webapp-dev-001"
vnet_address_space = ["10.0.0.0/16"]

frontend_subnet_address_prefix         = "10.0.1.0/24"
backend_subnet_address_prefix          = "10.0.2.0/24"
private_endpoint_subnet_address_prefix = "10.0.3.0/24"

# App Service Plan - Changed to support VNet Integration
app_service_plan_name         = "asp-webapp-dev-001"
app_service_plan_sku          = "P1v3" # ✅ Supports VNet Integration
app_service_plan_worker_count = 1      # ✅ Reduced for cost optimization

# Web Apps
frontend_app_name = "app-aedp-frontend-dev-002"
backend_app_name  = "app-aedp-backend-dev-002"
# Placeholder image used on first Terraform apply.
# App pipelines (aed-fe / aed-be) own the image after initial deploy.
# lifecycle ignore_changes on application_stack prevents Terraform from
# reverting back to this placeholder on subsequent applies.
frontend_docker_image = "acrsharedinc001.azurecr.io/aed-frontend:dev-latest"
backend_docker_image  = "acrsharedinc001.azurecr.io/aed-backend:dev-latest"

# Frontend App Settings
frontend_app_settings = {
  "WEBSITES_ENABLE_APP_SERVICE_STORAGE" = "false"
  "WEBSITES_PORT"                       = "3000"
  "NODE_ENV"                            = "production"
  "PYTHONUNBUFFERED"                    = "1"
  "WEBSITE_DNS_SERVER"                  = "168.63.129.16"
  "DOCKER_ENABLE_CI"                    = "true" # This makes App Service auto-pull new images
}

# Backend App Settings
backend_app_settings = {
  "WEBSITES_ENABLE_APP_SERVICE_STORAGE" = "false"
  "WEBSITES_PORT"                       = "5000"
  "PORT"                                = "5000"
  "HOST"                                = "0.0.0.0"
  "DOCKER_ENABLE_CI"                    = "true" # This makes App Service auto-pull new images

  # Database configuration
  "DB_DRIVER"     = "ODBC Driver 18 for SQL Server"
  "DB_TRUST_CERT" = "no"

  # Python/Flask specific
  "PYTHONUNBUFFERED" = "1"
  "FLASK_ENV"        = "production"

  "WEBSITE_DNS_SERVER" = "168.63.129.16"
}

# SQL Database
sql_server_name         = "sql-webapp-dev-001"
sql_database_name       = "sqldb-webapp-dev"
sql_administrator_login = "sqladmin"
sql_sku_name            = "S1" # ✅ Reduced for cost optimization
sql_max_size_gb         = 5    # ✅ Reduced for cost optimization

# Tags
tags = {
  Environment = "dev"
  Project     = "webapp"
  Owner       = "platform-team"
  CostCenter  = "IT-001"
  CreatedBy   = "terraform"
  Application = "web-application"
}

# =============================================================================
# Subnet Configuration
# =============================================================================
frontend_subnet_name         = "snet-frontend"
backend_subnet_name          = "snet-backend"
private_endpoint_subnet_name = "snet-private-endpoint"

# =============================================================================
# NSG Configuration
# =============================================================================
frontend_nsg_name = "nsg-frontend-dev"
backend_nsg_name  = "nsg-backend-dev"

frontend_nsg_security_rules = [
  {
    name                       = "AllowHTTPIn"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "80"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  },
  {
    name                       = "AllowHTTPSIn"
    priority                   = 110
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "443"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }
]

backend_nsg_security_rules = [
  {
    name                       = "AllowAppServiceIn"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "AzureCloud"
    destination_address_prefix = "*"
  }
]

# =============================================================================
# Private DNS Configuration
# =============================================================================
private_dns_zones = [
  "privatelink.azurewebsites.net",
  "privatelink.database.windows.net"
]

# =============================================================================
# App Service Configuration
# =============================================================================
app_service_os_type                    = "Linux"
frontend_https_only                    = true
backend_https_only                     = true
frontend_public_network_access_enabled = true
backend_public_network_access_enabled  = false
