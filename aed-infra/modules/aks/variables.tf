variable "resource_group_name" {
  description = "Resource group name"
  type        = string
}

variable "location" {
  description = "Azure region"
  type        = string
}

variable "cluster_name" {
  description = "AKS cluster name"
  type        = string
}

variable "kubernetes_version" {
  description = "Kubernetes version"
  type        = string
}

variable "sku_tier" {
  description = "AKS SKU tier"
  type        = string
  default     = "Standard"
}

# ──────────────────────────────────────────────
# Networking
# ──────────────────────────────────────────────
variable "vnet_subnet_id" {
  description = "Subnet ID for AKS nodes"
  type        = string
}

variable "service_cidr" {
  description = "Kubernetes service CIDR"
  type        = string
}

variable "dns_service_ip" {
  description = "Kubernetes DNS service IP"
  type        = string
}

variable "pod_cidr" {
  description = "Pod CIDR for CNI Overlay"
  type        = string
}


# ──────────────────────────────────────────────
# System Node Pool
# ──────────────────────────────────────────────
variable "system_node_pool" {
  description = "System node pool configuration"
  type = object({
    name            = string
    vm_size         = string
    node_count      = number
    os_disk_size_gb = number
    os_disk_type    = string
    max_pods        = number
    zones           = list(string)
  })
}

# ──────────────────────────────────────────────
# Additional Node Pools
# ──────────────────────────────────────────────
variable "additional_node_pools" {
  description = "Map of additional node pools"
  type = map(object({
    name                 = string
    vm_size              = string
    node_count           = number
    os_disk_size_gb      = number
    os_disk_type         = string
    os_sku               = string
    max_pods             = number
    zones                = list(string)
    mode                 = string
    orchestrator_version = optional(string, null)
    labels               = map(string)
    taints               = list(string)
    tags                 = map(string)
  }))
  default = {}
}

# ──────────────────────────────────────────────
# Integrations
# ──────────────────────────────────────────────
variable "acr_id" {
  description = "ACR resource ID for AcrPull"
  type        = string
}

variable "key_vault_id" {
  description = "Key Vault resource ID"
  type        = string
}

variable "log_analytics_workspace_id" {
  description = "Log Analytics workspace ID"
  type        = string
}

variable "tenant_id" {
  description = "Azure AD tenant ID"
  type        = string
}

variable "tags" {
  description = "Tags"
  type        = map(string)
  default     = {}
}

variable "backend_namespace" {
  description = "K8s namespace where backend pods will run (created by Helm)"
  type        = string
  default     = "backend"
}

variable "backend_service_account_name" {
  description = "K8s service account name for backend pods (created by Helm)"
  type        = string
  default     = "backend-sa"
}

# for role assignments to allow ADO pipelines to access AKS for deployments
variable "ado_wif_client_id" {
  description = "Client ID of the Azure DevOps WIF service connection"
  type        = string
}

variable "ado_wif_principal_id" {
  description = "Object ID of Azure DevOps Service Principal"
  type        = string
}