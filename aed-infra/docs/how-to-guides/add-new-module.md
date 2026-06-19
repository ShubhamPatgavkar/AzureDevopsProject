# How-To: Add a New Terraform Module

> **Goal:** Create a reusable module under `modules/`, call it from an environment, and expose its outputs — following the conventions already established in this repository.

---

## Module Conventions in This Repository

| Convention | Detail |
|---|---|
| Folder | `modules/<resource-type>/` — use kebab-case |
| Files | `main.tf`, `variables.tf`, `outputs.tf` — always present |
| Naming | Resources named with environment/project prefix via variables |
| Tagging | Always accept a `tags` variable of type `map(string)` |
| No hardcoding | All names, locations, SKUs come from variables |

---

## Step 1 — Create the Module Folder

Example: adding a Redis Cache module.

```bash
mkdir modules/redis-cache
touch modules/redis-cache/main.tf
touch modules/redis-cache/variables.tf
touch modules/redis-cache/outputs.tf
```

---

## Step 2 — Write `variables.tf`

Define every value the module needs. Always provide descriptions. Use validation blocks for constrained values.

```hcl
# modules/redis-cache/variables.tf

variable "name" {
  description = "Name of the Redis Cache instance"
  type        = string
}

variable "resource_group_name" {
  description = "Name of the resource group"
  type        = string
}

variable "location" {
  description = "Azure region"
  type        = string
}

variable "sku_name" {
  description = "Redis Cache SKU: Basic, Standard, or Premium"
  type        = string
  default     = "Standard"

  validation {
    condition     = contains(["Basic", "Standard", "Premium"], var.sku_name)
    error_message = "sku_name must be Basic, Standard, or Premium."
  }
}

variable "capacity" {
  description = "Redis cache capacity (0-6)"
  type        = number
  default     = 1
}

variable "tags" {
  description = "Resource tags"
  type        = map(string)
  default     = {}
}
```

---

## Step 3 — Write `main.tf`

```hcl
# modules/redis-cache/main.tf

resource "azurerm_redis_cache" "this" {
  name                = var.name
  location            = var.location
  resource_group_name = var.resource_group_name
  capacity            = var.capacity
  family              = var.sku_name == "Premium" ? "P" : "C"
  sku_name            = var.sku_name

  non_ssl_port_enabled          = false
  minimum_tls_version           = "1.2"
  public_network_access_enabled = false

  redis_configuration {
    maxmemory_policy = "allkeys-lru"
  }

  tags = var.tags
}
```

---

## Step 4 — Write `outputs.tf`

Expose everything a caller might need. Use clear descriptions.

```hcl
# modules/redis-cache/outputs.tf

output "id" {
  description = "Resource ID of the Redis Cache"
  value       = azurerm_redis_cache.this.id
}

output "hostname" {
  description = "Redis hostname"
  value       = azurerm_redis_cache.this.hostname
}

output "primary_connection_string" {
  description = "Primary connection string (sensitive)"
  value       = azurerm_redis_cache.this.primary_connection_string
  sensitive   = true
}
```

---

## Step 5 — Call the Module from an Environment

Open the environment's `main.tf` (e.g. `environments/dev/main.tf`) and add:

```hcl
module "redis" {
  source = "../../modules/redis-cache"

  name                = "redis-${var.project_code}-${var.environment}-001"
  resource_group_name = module.resource_group.resource_group_name
  location            = var.location
  sku_name            = var.redis_sku_name
  capacity            = var.redis_capacity
  tags                = var.tags
}
```

Add matching variables to `environments/dev/variables.tf`:

```hcl
variable "redis_sku_name" {
  description = "Redis SKU tier"
  type        = string
  default     = "Standard"
}

variable "redis_capacity" {
  description = "Redis capacity"
  type        = number
  default     = 1
}
```

And values to `environments/dev/terraform.tfvars`:

```hcl
redis_sku_name = "Standard"
redis_capacity = 1
```

---

## Step 6 — Expose Outputs (Optional)

If other parts of the system need the Redis hostname, add to `environments/dev/outputs.tf`:

```hcl
output "redis_hostname" {
  description = "Redis Cache hostname"
  value       = module.redis.hostname
}
```

---

## Step 7 — Validate

```bash
cd environments/dev
terraform init    # downloads new module
terraform validate
terraform plan -var-file="terraform.tfvars"
```

Check the plan shows the new `azurerm_redis_cache.this` resource.

---

## Step 8 — Add to the Reference Docs

Update [reference/modules.md](../reference/modules.md) to document the new module's inputs, outputs, and usage.

---

## Checklist

- [ ] Module folder created under `modules/`
- [ ] `main.tf`, `variables.tf`, `outputs.tf` all present
- [ ] All inputs have descriptions and types
- [ ] Sensitive outputs marked `sensitive = true`
- [ ] `tags` variable accepted and passed to all resources
- [ ] Module called from environment `main.tf`
- [ ] Environment variables and tfvars updated
- [ ] `terraform validate` passes
- [ ] Reference docs updated
