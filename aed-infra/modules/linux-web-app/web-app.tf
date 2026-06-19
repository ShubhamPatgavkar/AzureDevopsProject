# checkov:skip=CKV_AZURE_88:Azure Files not required for Docker containers
# checkov:skip=CKV_AZURE_13:Authentication handled at application layer
resource "azurerm_linux_web_app" "linux_web_app" {
  name                = var.web_app_name
  location            = var.location
  resource_group_name = var.resource_group_name
  service_plan_id     = var.app_service_plan_id

  https_only                    = var.https_only
  public_network_access_enabled = var.public_network_access_enabled
  virtual_network_subnet_id     = var.vnet_integration_subnet_id
  client_certificate_enabled    = true
  client_certificate_mode       = "Optional"

  identity {
    type = "SystemAssigned"
  }

  site_config {
    container_registry_use_managed_identity = true
    vnet_route_all_enabled                  = true
    http2_enabled                           = true
    minimum_tls_version                     = "1.2"
    ftps_state                              = "Disabled"

    dynamic "ip_restriction" {
      for_each = var.ip_restrictions

      content {
        name                      = ip_restriction.value.name
        priority                  = ip_restriction.value.priority
        action                    = ip_restriction.value.action
        ip_address                = lookup(ip_restriction.value, "ip_address", null)
        service_tag               = lookup(ip_restriction.value, "service_tag", null)
        virtual_network_subnet_id = lookup(ip_restriction.value, "virtual_network_subnet_id", null)
      }
    }

    application_stack {
      docker_image_name = var.docker_image
    }
  }

  logs {
    detailed_error_messages = true
    failed_request_tracing  = true

    http_logs {
      file_system {
        retention_in_days = 7
        retention_in_mb   = 35
      }
    }
  }

  app_settings = var.app_settings
  tags         = var.tags

  # Terraform creates the web app with a placeholder image (nginx:latest).
  # After first deploy the application pipeline owns the container image —
  # ignore_changes prevents Terraform from reverting it on subsequent applies.
  lifecycle {
    ignore_changes = [site_config[0].application_stack]
  }
}

# resource "azurerm_role_assignment" "acr_pull" {
#   scope                = var.acr_id
#   role_definition_name = "AcrPull"
#   principal_id         = azurerm_linux_web_app.linux_web_app.identity[0].principal_id
# }
