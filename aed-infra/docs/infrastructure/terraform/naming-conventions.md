# Naming Conventions

Consistent naming across all Azure resources and Terraform code makes the codebase searchable, reduces confusion in the Azure portal, and ensures uniqueness across environments.

---

## Azure Resource Naming Pattern

Most resources follow this pattern:

```
<resource-type-prefix>-<project>-<environment>-<instance>
```

Where `<instance>` is a zero-padded 3-digit number (e.g. `001`, `002`).

### Examples from the Codebase

| Resource | Name | Pattern |
|---|---|---|
| Resource group (dev) | `rg-aedp-dev-aedp-002` | `rg-{project}-{env}-{project}-{instance}` |
| Resource group (prod) | `rg-prod-infra` | Custom (prod uses simplified naming) |
| VNet (dev) | `vnet-webapp-dev-001` | `vnet-{project}-{env}-{instance}` |
| App Service Plan | `asp-webapp-dev-001` | `asp-{project}-{env}-{instance}` |
| Frontend Web App | `app-frontend-dev-002` | `app-{role}-{env}-{instance}` |
| Backend Web App | `app-backend-dev-002` | `app-{role}-{env}-{instance}` |
| SQL Server (dev) | `sql-webapp-dev-001` | `sql-{project}-{env}-{instance}` |
| SQL Database (dev) | `sqldb-webapp-dev` | `sqldb-{project}-{env}` |
| AKS cluster | `aks-prod-public` | `aks-{env}-{tier}` |
| Log Analytics | `log-myapp-prod-centralindia` | `log-{project}-{env}-{region}` |
| App Insights | `appi-{project}-{env}-{region}` | Normalised from variables |
| Storage account | `staedptfstateinc001` | `sta{project}{purpose}{instance}` (no hyphens — storage account limitation) |
| Shared resource group | `rg-aedp-shared-inc-001` | `rg-{project}-shared-{team}-{instance}` |
| ACR | `acrsharedinc001` | `acr{project}{team}{instance}` (no hyphens) |
| Key Vault | `aed-prod-key-vault` | `{project}-{env}-key-vault` |
| Private endpoint | `pe-{sql-server-name}` | `pe-{target-resource-name}` |

---

## Resource Type Prefixes

| Prefix | Azure resource type |
|---|---|
| `rg-` | Resource Group |
| `vnet-` | Virtual Network |
| `snet-` | Subnet |
| `nsg-` | Network Security Group |
| `aks-` | AKS Cluster |
| `asp-` | App Service Plan |
| `app-` | Web App / Function App |
| `sql-` | SQL Server |
| `sqldb-` | SQL Database |
| `pe-` | Private Endpoint |
| `log-` | Log Analytics Workspace |
| `appi-` | Application Insights |
| `ag-` | Monitor Action Group |
| `alert-` | Metric Alert |
| `id-` | User-Assigned Managed Identity |
| `sta` | Storage Account (no hyphen — Azure limitation) |
| `acr` | Container Registry (no hyphen) |
| `kv-` | Key Vault |

---

## Environment Identifiers

| Environment | Identifier used in names |
|---|---|
| Development | `dev` |
| QA | `qa` |
| Production | `prod` |

---

## Terraform Variable Naming

Variables in `variables.tf` follow `snake_case`:

```hcl
variable "resource_group_name" {}
variable "aks_cluster_name" {}
variable "sql_admin_username" {}
variable "log_analytics_retention_days" {}
```

Prefix variables with the resource type for clarity when a module has many inputs:

```hcl
variable "aks_system_node_vm_size" {}
variable "aks_system_node_count" {}
variable "aks_app_node_vm_size" {}
variable "aks_app_node_count" {}
```

---

## Terraform Output Naming

Outputs use `snake_case` and describe what is returned, not where it came from:

```hcl
output "aks_cluster_name" {}       # not "cluster_name" or "aks_name"
output "sql_server_fqdn" {}        # not "fqdn" or "server_fqdn"
output "key_vault_url" {}
output "resource_group_name" {}
output "backend_workload_identity_client_id" {}
```

---

## Tagging Convention

All resources are tagged via a `local.common_tags` or `local.default_tags` map passed as `tags = local.common_tags`:

```hcl
locals {
  common_tags = {
    Environment = var.environment          # "dev" / "qa" / "prod"
    Project     = var.project_name         # "myapp" / "aedp"
    ManagedBy   = "Terraform"
    Owner       = var.owner                # "DevOps"
    Module      = "monitoring"             # module name (set per module)
  }
}
```

Tags enable:
- Cost allocation in Azure Cost Management (filter by `Environment`)
- Identification of Terraform-managed resources (`ManagedBy = Terraform`)
- Ownership tracking for incident response

---

## Storage Account and ACR Naming

Azure Storage Accounts and Container Registries **cannot contain hyphens** and must be globally unique. The pattern used:

```
Storage: sta + {project} + {purpose} + {team} + {instance}
         staedptfstateinc001   → sta + aedp + tfstate + inc + 001

ACR:     acr + {project} + {team} + {instance}
         acrsharedinc001       → acr + shared + inc + 001
```

Both are all-lowercase.
