# Environment and Project Configuration
variable "environment" {
  description = "Environment name (e.g., dev, qa, prod)"
  type        = string
}

variable "pipeline_spn_object_id" {
  description = "Object ID of the Azure DevOps service principal used by the pipeline service connection. Granted Website Contributor on the resource group so it can deploy container images to web apps."
  type        = string
}

variable "project_code" {
  description = "Project code for resource naming"
  type        = string
}

variable "instance" {
  description = "Instance identifier for resource naming"
  type        = string
  default     = "001"
}

variable "location" {
  description = "Azure region for resources"
  type        = string
  default     = "East US"
}

# Existing Resources
variable "key_vault_name" {
  description = "Name of the existing Key Vault"
  type        = string
}

variable "key_vault_resource_group_name" {
  description = "Resource group name of the existing Key Vault"
  type        = string
}

variable "acr_name" {
  description = "Name of the existing Azure Container Registry"
  type        = string
}

variable "acr_resource_group_name" {
  description = "Resource group name of the existing Azure Container Registry"
  type        = string
}

variable "acr_login_server" {
  description = "Login server URL of the existing Azure Container Registry"
  type        = string
}

# Networking
variable "vnet_name" {
  description = "Name of the virtual network"
  type        = string
}

variable "vnet_address_space" {
  description = "Address space for the virtual network"
  type        = list(string)
  default     = ["10.0.0.0/16"]
}

variable "frontend_subnet_address_prefix" {
  description = "Address prefix for frontend subnet"
  type        = string
  default     = "10.0.1.0/24"
}

variable "backend_subnet_address_prefix" {
  description = "Address prefix for backend subnet"
  type        = string
  default     = "10.0.2.0/24"
}

variable "private_endpoint_subnet_address_prefix" {
  description = "Address prefix for private endpoint subnet"
  type        = string
  default     = "10.0.3.0/24"
}

# App Service Plan
variable "app_service_plan_name" {
  description = "Name of the App Service Plan"
  type        = string
}

variable "app_service_plan_sku" {
  description = "SKU for the App Service Plan"
  type        = string
  default     = "P1v3"
}

variable "app_service_plan_worker_count" {
  description = "Number of workers for the App Service Plan"
  type        = number
  default     = 1
}

# Web Apps
variable "frontend_app_name" {
  description = "Name of the frontend web app"
  type        = string
}

variable "backend_app_name" {
  description = "Name of the backend web app"
  type        = string
}

variable "frontend_docker_image" {
  description = "Docker image for frontend app (without registry URL)"
  type        = string
}

variable "backend_docker_image" {
  description = "Docker image for backend app (without registry URL)"
  type        = string
}

variable "frontend_app_settings" {
  description = "App settings for frontend web app"
  type        = map(string)
  default     = {}
}

variable "backend_app_settings" {
  description = "App settings for backend web app"
  type        = map(string)
  default     = {}
}

# SQL Database
variable "sql_server_name" {
  description = "Name of the SQL server"
  type        = string
}

variable "sql_database_name" {
  description = "Name of the SQL database"
  type        = string
}

variable "sql_administrator_login" {
  description = "Administrator login for the SQL server"
  type        = string
  default     = "sqladmin"
}

variable "sql_sku_name" {
  description = "SKU name for the SQL database"
  type        = string
  default     = "S1"
}

variable "sql_max_size_gb" {
  description = "Maximum size of the database in GB"
  type        = number
  default     = 32
}

# Tags
variable "tags" {
  description = "Tags to apply to resources"
  type        = map(string)
  default = {
    Environment = "qa"
    Project     = "web-app"
  }
}

# =============================================================================
# Subnet Configuration
# =============================================================================
variable "frontend_subnet_name" {
  description = "Name of the frontend subnet"
  type        = string
  default     = "snet-frontend"
}

variable "backend_subnet_name" {
  description = "Name of the backend subnet"
  type        = string
  default     = "snet-backend"
}

variable "private_endpoint_subnet_name" {
  description = "Name of the private endpoint subnet"
  type        = string
  default     = "snet-private-endpoint"
}

# =============================================================================
# NSG Configuration
# =============================================================================
variable "frontend_nsg_name" {
  description = "Name of the frontend NSG"
  type        = string
  default     = "nsg-frontend"
}

variable "backend_nsg_name" {
  description = "Name of the backend NSG"
  type        = string
  default     = "nsg-backend"
}

variable "frontend_nsg_security_rules" {
  description = "Security rules for frontend NSG"
  type = list(object({
    name                       = string
    priority                   = number
    direction                  = string
    access                     = string
    protocol                   = string
    source_port_range          = string
    destination_port_range     = string
    source_address_prefix      = string
    destination_address_prefix = string
  }))
  default = [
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
}

variable "backend_nsg_security_rules" {
  description = "Security rules for backend NSG"
  type = list(object({
    name                       = string
    priority                   = number
    direction                  = string
    access                     = string
    protocol                   = string
    source_port_range          = string
    destination_port_range     = string
    source_address_prefix      = string
    destination_address_prefix = string
  }))
  default = [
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
}

# =============================================================================
# Private DNS Configuration
# =============================================================================
variable "private_dns_zones" {
  description = "List of private DNS zones to create"
  type        = list(string)
  default = [
    "privatelink.azurewebsites.net",
    "privatelink.database.windows.net"
  ]
}

# =============================================================================
# App Service Configuration
# =============================================================================
variable "app_service_os_type" {
  description = "OS type for App Service Plan (Linux or Windows)"
  type        = string
  default     = "Linux"
}

variable "frontend_https_only" {
  description = "Whether to enforce HTTPS only for frontend app"
  type        = bool
  default     = true
}

variable "backend_https_only" {
  description = "Whether to enforce HTTPS only for backend app"
  type        = bool
  default     = true
}

variable "frontend_public_network_access_enabled" {
  description = "Whether public network access is enabled for frontend app"
  type        = bool
  default     = true
}

variable "backend_public_network_access_enabled" {
  description = "Whether public network access is enabled for backend app"
  type        = bool
  default     = false
}

# =============================================================================
# Monitoring Configuration
# =============================================================================
variable "monitoring_enable_alerts" {
  description = "Enable monitoring alerts for the environment"
  type        = bool
  default     = false
}

variable "monitoring_enable_app_service_health_check_alert" {
  description = "Enable App Service health check alerts. Requires health checks to be configured on the apps."
  type        = bool
  default     = false
}

variable "monitoring_log_analytics_retention_days" {
  description = "Retention period for the monitoring Log Analytics workspace"
  type        = number
  default     = 30
}

variable "monitoring_log_analytics_daily_quota_gb" {
  description = "Daily ingestion quota for the monitoring Log Analytics workspace"
  type        = number
  default     = 5
}

variable "monitoring_alert_email_receivers" {
  description = "Email addresses that receive monitoring alerts"
  type        = list(string)
  default     = []
}

variable "monitoring_alert_webhook_url" {
  description = "Webhook URL for monitoring alerts"
  type        = string
  default     = null
  sensitive   = true
}
