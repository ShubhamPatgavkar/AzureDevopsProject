# ──────────────────────────────────────────────
# General
# ──────────────────────────────────────────────
variable "environment" {
  description = "Environment name"
  type        = string
  default     = "prod"

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Environment must be dev, staging, or prod."
  }
}

variable "project_name" {
  description = "Project name used for resource naming"
  type        = string
}

variable "location" {
  description = "Azure region for all resources"
  type        = string
  default     = "East US"
}

variable "owner" {
  description = "Owner of the resources"
  type        = string
  default     = "DevOps"
}

variable "resource_group_name" {
  description = "Name of the resource group"
  type        = string
}



# ──────────────────────────────────────────────
# AKS
# ──────────────────────────────────────────────
variable "aks_cluster_name" {
  description = "Name of the AKS cluster"
  type        = string
  default     = "aks-prod-private"
}

variable "kubernetes_version" {
  description = "Kubernetes version"
  type        = string
  default     = "1.29"
}

variable "aks_system_node_vm_size" {
  description = "VM size for system node pool"
  type        = string
  default     = "Standard_D4s_v5"
}


variable "aks_system_node_count" {
  description = "Number of nodes in system pool"
  type        = number
  default     = 2
}

variable "aks_app_node_vm_size" {
  description = "VM size for app node pool"
  type        = string
  default     = "Standard_D4s_v5"
}

variable "aks_app_node_count" {
  description = "Number of nodes in app pool"
  type        = number
  default     = 2
}

variable "aks_sku_tier" {
  description = "AKS SKU tier (Free or Standard)"
  type        = string
  default     = "Standard"

  validation {
    condition     = contains(["Free", "Standard", "Premium"], var.aks_sku_tier)
    error_message = "AKS SKU tier must be Free, Standard, or Premium."
  }
}

variable "aks_service_cidr" {
  description = "Service CIDR for AKS (must not overlap with VNet)"
  type        = string
  default     = "172.16.0.0/16"
}

variable "aks_dns_service_ip" {
  description = "DNS service IP (must be within service_cidr)"
  type        = string
  default     = "172.16.0.10"
}

variable "aks_pod_cidr" {
  description = "Pod CIDR for CNI Overlay"
  type        = string
  default     = "192.168.0.0/16"
}

# ──────────────────────────────────────────────
# Workload Identity (for Helm alignment)
# ──────────────────────────────────────────────
variable "backend_namespace" {
  description = "K8s namespace for backend (Helm will create this)"
  type        = string
  default     = "backend"
}

variable "backend_service_account_name" {
  description = "K8s service account for backend (Helm will create this)"
  type        = string
  default     = "backend-sa"
}


# ──────────────────────────────────────────────
# SQL Server
# ──────────────────────────────────────────────
variable "sql_admin_username" {
  description = "SQL Server admin username"
  type        = string
  sensitive   = true
}

# ──────────────────────────────────────────────
# Existing Resources (Data Sources)
# ──────────────────────────────────────────────
variable "existing_acr_name" {
  description = "Name of the existing Azure Container Registry"
  type        = string
}

variable "existing_acr_resource_group" {
  description = "Resource group of the existing ACR"
  type        = string
}

variable "existing_keyvault_name" {
  description = "Name of the existing Key Vault"
  type        = string
}

variable "existing_keyvault_resource_group" {
  description = "Resource group of the existing Key Vault"
  type        = string
}

# ──────────────────────────────────────────────
# Log Analytics
# ──────────────────────────────────────────────
variable "log_analytics_retention_days" {
  description = "Retention in days for Log Analytics"
  type        = number
  default     = 30
}

variable "log_analytics_daily_quota_gb" {
  description = "Daily ingestion cap in GB for Log Analytics. Set to -1 for unlimited."
  type        = number
  default     = -1
}

variable "ado_wif_client_id" {
  description = "Client ID of the Azure DevOps WIF service connection"
  type        = string
}

variable "ado_wif_principal_id" {
  description = "Object ID of Azure DevOps Service Principal"
  type        = string
}