# Module Usage

## Using an Existing Module

All reusable infrastructure is packaged as Terraform modules under `modules/`. To use a module in an environment:

```hcl
# environments/prod/main.tf
module "sql" {
  source = "../../modules/sql"

  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sql_server_name     = "my-prod-sql-server"
  sql_admin_username  = var.sql_admin_username
  key_vault_id        = data.azurerm_key_vault.shared.id
  tags                = local.common_tags
}
```

Consume the module's outputs in the same file:

```hcl
module "private_endpoint" {
  source = "../../modules/private-endpoint"

  sql_server_id = module.sql.sql_server_id
  subnet_id     = module.networking.subnet_ids["snet-private-endpoints"]
  ...
}
```

---

## Module Catalogue

| Module | Path | What it provisions |
|---|---|---|
| `acr` | `modules/acr` | Azure Container Registry |
| `aks` | `modules/aks` | AKS cluster, node pools, OIDC, workload identity |
| `app-service-plan` | `modules/app-service-plan` | App Service Plan |
| `linux-web-app` | `modules/linux-web-app` | Linux Web App (Docker container) |
| `monitoring` | `modules/monitoring` | Log Analytics, App Insights, alerts, action groups |
| `network-security-group` | `modules/network-security-group` | NSG with rules |
| `networking` | `modules/networking` | VNet, subnets, delegations |
| `private-dns` | `modules/private-dns` | Private DNS zones + VNet links |
| `private-endpoint` | `modules/private-endpoint` | Private endpoints |
| `resource-group` | `modules/resource-group` | Resource group with standard tags |
| `security` | `modules/security` | Defender, NSG policies |
| `sql` | `modules/sql` | SQL Server, database, auditing |
| `storage` | `modules/storage` | Storage account |

---

## Creating a New Module

### 1 — Create the module directory

```bash
mkdir modules/my-new-service
```

### 2 — Write `variables.tf`

Declare all inputs. Always include `resource_group_name`, `location`, and `tags`:

```hcl
variable "resource_group_name" {
  description = "Resource group to deploy into"
  type        = string
}

variable "location" {
  description = "Azure region"
  type        = string
}

variable "name" {
  description = "Name of the resource"
  type        = string
}

variable "tags" {
  description = "Resource tags"
  type        = map(string)
  default     = {}
}
```

### 3 — Write `main.tf`

```hcl
resource "azurerm_redis_cache" "main" {
  name                = var.name
  location            = var.location
  resource_group_name = var.resource_group_name
  capacity            = var.capacity
  family              = var.family
  sku_name            = var.sku_name
  tags                = var.tags
}
```

### 4 — Write `outputs.tf`

```hcl
output "id" {
  description = "Resource ID of the Redis Cache"
  value       = azurerm_redis_cache.main.id
}

output "hostname" {
  description = "Hostname of the Redis Cache"
  value       = azurerm_redis_cache.main.hostname
}
```

### 5 — Call the module from an environment

```hcl
# environments/prod/main.tf
module "redis" {
  source = "../../modules/my-new-service"

  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  name                = "redis-prod-001"
  tags                = local.common_tags
}
```

### 6 — Export outputs if needed downstream

```hcl
# environments/prod/outputs.tf
output "redis_hostname" {
  value = module.redis.hostname
}
```

---

## Module Conventions

| Convention | Details |
|---|---|
| All inputs must have `description` | Required — enforced in code review |
| `tags` variable must have `default = {}` | Allows calling module without tags in tests |
| No hardcoded values | Names, regions, SKUs must be variables |
| Outputs must have `description` | So callers know what they're consuming |
| No nested module calls | Keep modules flat — environments call modules, modules don't call other modules |
| One resource type per file | e.g. `sql-server.tf` and `database.tf` separate, not one big `main.tf` |
