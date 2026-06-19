# ──────────────────────────────────────────────
# General
# ──────────────────────────────────────────────
environment         = "prod"
project_name        = "myapp"
location            = "Central India"
owner               = "DevOps"
resource_group_name = "rg-prod-infra"


# ──────────────────────────────────────────────
# AKS
# ──────────────────────────────────────────────
aks_cluster_name        = "aks-prod-public"
kubernetes_version      = "1.35.4"
aks_sku_tier            = "Standard"
aks_system_node_vm_size = "Standard_B2s_v2"
aks_system_node_count   = 2
aks_app_node_vm_size    = "Standard_B2s_v2"
aks_app_node_count      = 2
aks_service_cidr        = "172.16.0.0/16"
aks_dns_service_ip      = "172.16.0.10"
aks_pod_cidr            = "192.168.0.0/16"

# ──────────────────────────────────────────────
# Workload Identity (must match Helm values)
# ──────────────────────────────────────────────
backend_namespace            = "backend"
backend_service_account_name = "backend-sa"


# ──────────────────────────────────────────────
# SQL Server (password auto-generated and stored in Key Vault)
# ──────────────────────────────────────────────
sql_admin_username = "sqladminprod2"

# ──────────────────────────────────────────────
# Existing Resources (Data Sources)
# ──────────────────────────────────────────────
existing_acr_name                = "acrsharedinc001"
existing_acr_resource_group      = "rg-aedp-shared-inc-001"
existing_keyvault_name           = "aed-prod-key-vault-001"
existing_keyvault_resource_group = "rg-aedp-shared-inc-001"

# ──────────────────────────────────────────────
# Monitoring
# ──────────────────────────────────────────────
log_analytics_retention_days = 90
log_analytics_daily_quota_gb = -1
