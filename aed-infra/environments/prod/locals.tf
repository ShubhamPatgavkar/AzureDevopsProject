locals {
  common_tags = {
    Environment = var.environment
    Project     = var.project_name
    ManagedBy   = "Terraform"
    Owner       = var.owner
  }

  vnet_config = {
    name          = "VNet-PROD"
    address_space = ["10.30.0.0/16"]
  }

  # Subnets — clean, no NSG rules here
  # NSGs handled separately in networking module or standalone
  subnets = {
    aks = {
      name              = "snet-aks-nodes"
      address_prefix    = "10.30.2.0/24"
      service_endpoints = []
    }

    private_endpoints = {
      name              = "snet-private-endpoints"
      address_prefix    = "10.30.4.0/24"
      service_endpoints = []
    }
  }

  aks_node_pools = {
    app = {
      name                 = "app"
      vm_size              = var.aks_app_node_vm_size
      node_count           = var.aks_app_node_count
      os_disk_size_gb      = 128
      os_disk_type         = "Managed"
      os_sku               = "Ubuntu"
      max_pods             = 50
      zones                = ["1"]
      mode                 = "User"
      orchestrator_version = null
      labels = {
        "workload-type" = "application"
        "environment"   = var.environment
      }
      taints = []
      tags = {
        NodePoolType = "Application"
      }
    }
  }

  sql_config = {
    server_name                   = "my-prod-sql-server"
    version                       = "12.0"
    administrator_login           = var.sql_admin_username
    minimum_tls_version           = "1.2"
    public_network_access_enabled = false

    database = {
      name           = "prod_db"
      collation      = "SQL_Latin1_General_CP1_CI_AS"
      max_size_gb    = 50
      sku_name       = "S1"
      zone_redundant = false
    }
  }
}