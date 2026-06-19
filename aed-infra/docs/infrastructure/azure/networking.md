# Networking

See [../../architecture/network-architecture.md](../../architecture/network-architecture.md) for topology diagrams and the full VNet/subnet layout.

This document covers the Terraform implementation details.

---

## Terraform Modules

| Module | Purpose |
|---|---|
| `modules/networking` | VNet, subnets, service endpoints, delegations |
| `modules/network-security-group` | NSG with security rules |
| `modules/private-endpoint` | Private endpoints for PaaS services |
| `modules/private-dns` | Private DNS zones and VNet links |

---

## VNet and Subnets

The `networking` module creates the VNet and all subnets in one call using a `for_each` over a subnets map:

```hcl
# environments/prod/locals.tf (simplified)
locals {
  subnets = {
    aks = {
      name           = "snet-aks-nodes"
      address_prefix = "10.30.2.0/24"
    }
    private_endpoints = {
      name           = "snet-private-endpoints"
      address_prefix = "10.30.4.0/24"
    }
  }
}
```

### Subnet Delegations (Dev/QA)

App Service VNet integration requires subnet delegation:

```hcl
delegation = {
  name = "appservice-delegation"
  service_delegation = {
    name    = "Microsoft.Web/serverFarms"
    actions = ["Microsoft.Network/virtualNetworks/subnets/action"]
  }
}
```

---

## Network Security Groups

NSGs are provisioned by `modules/network-security-group` and associated with subnets. The module accepts a list of security rules:

```hcl
module "nsg_frontend" {
  source = "../../modules/network-security-group"

  name                = "nsg-frontend-dev"
  resource_group_name = azurerm_resource_group.main.name
  location            = var.location

  security_rules = [
    {
      name                       = "allow-https"
      priority                   = 100
      direction                  = "Inbound"
      access                     = "Allow"
      protocol                   = "Tcp"
      destination_port_range     = "443"
      source_address_prefix      = "*"
      destination_address_prefix = "*"
    }
  ]
}
```

---

## Private Endpoints

Private endpoints are created by `modules/private-endpoint`. Each endpoint:
1. Gets a private NIC in the `snet-private-endpoints` subnet
2. Has a DNS A-record written to the private DNS zone
3. Connects to the target PaaS service's private link

```hcl
module "sql_private_endpoint" {
  source = "../../modules/private-endpoint"

  name                = "pe-my-prod-sql-server"
  resource_group_name = azurerm_resource_group.main.name
  location            = var.location
  subnet_id           = module.networking.subnet_ids["private_endpoints"]
  target_resource_id  = module.sql.sql_server_id
  subresource_name    = "sqlServer"
}
```

---

## Private DNS Zones

```hcl
module "dns" {
  source = "../../modules/private-dns"

  resource_group_name = azurerm_resource_group.main.name
  vnet_id             = module.networking.vnet_id

  dns_zones = [
    "privatelink.database.windows.net"
  ]
}
```

The module creates:
- The DNS zone resource
- A VNet link so the zone applies to this environment's VNet
- DNS A-records are added by the private endpoint module

---

## App Service VNet Integration (Dev/QA)

App Service apps are VNet-integrated using the `vnet_subnet_id` parameter in the `linux-web-app` module. This routes all outbound traffic from the app through the VNet, allowing it to reach the SQL private endpoint.

A critical setting required for VNet-integrated App Service DNS resolution:

```hcl
app_settings = {
  "WEBSITE_DNS_SERVER" = "168.63.129.16"  # Azure internal DNS — resolves private DNS zones
}
```

Without this, App Service uses its own DNS resolver which doesn't know about the private DNS zones, causing SQL connectivity failures.
