# Terraform Structure

## Repository Layout

```
aed-infra/
├── environments/           # Per-environment Terraform root modules
│   ├── dev/                # Dev environment (North Europe, App Service)
│   │   ├── main.tf         # Module calls
│   │   ├── variables.tf    # Input variable declarations
│   │   ├── terraform.tfvars# Actual values for dev
│   │   ├── outputs.tf      # Exported values (SQL FQDN, AKS name, etc.)
│   │   ├── backend.tf      # Remote state backend config
│   │   ├── providers.tf    # AzureRM + AzureAD provider config
│   │   └── versions.tf     # Required provider versions
│   ├── qa/                 # QA environment (same structure as dev)
│   └── prod/               # Prod environment (AKS-based)
│       ├── data.tf         # Data sources (existing ACR, KV)
│       ├── locals.tf       # Computed values (tags, VNet config, subnets)
│       └── ...
│
├── modules/                # Reusable Terraform modules
│   ├── acr/                # Azure Container Registry
│   ├── aks/                # Azure Kubernetes Service
│   ├── app-service-plan/   # App Service Plan
│   ├── linux-web-app/      # Linux Web App
│   ├── monitoring/         # Full observability stack
│   ├── network-security-group/
│   ├── networking/         # VNet + subnets
│   ├── private-dns/        # Private DNS zones + VNet links
│   ├── private-endpoint/   # Private endpoints
│   ├── resource-group/     # Resource group with tags
│   ├── security/           # Defender, NSG rules, policies
│   ├── sql/                # SQL Server + database + audit
│   └── storage/            # Storage accounts
│
├── pipelines/              # Azure DevOps YAML pipelines
│   ├── dev-infra-pipeline.yml
│   ├── qa-pipeline.yml
│   ├── prod-infra-pipeline.yml
│   ├── destroy-infra-pipeline.yml
│   └── templates/          # Reusable pipeline templates
│
└── docs/                   # This documentation
```

---

## Module System

Modules follow a standard structure:

```
modules/<module-name>/
├── main.tf       # Resource definitions
├── variables.tf  # Input variables (all typed, described)
├── outputs.tf    # Output values for consumption by environments
└── <topic>.tf    # Additional files for logical grouping (e.g. roles.tf, identity.tf)
```

Environments call modules like this:

```hcl
# environments/prod/main.tf
module "networking" {
  source = "../../modules/networking"

  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  vnet_name           = local.vnet_config.name
  vnet_address_space  = local.vnet_config.address_space
  subnets             = local.subnets
  tags                = local.common_tags
}
```

Module outputs are consumed directly:

```hcl
module "aks" {
  source     = "../../modules/aks"
  vnet_subnet_id = module.networking.subnet_ids["snet-aks-nodes"]
  ...
}
```

---

## Environment Root Module Pattern

Each environment's root module follows the same pattern:

1. **`backend.tf`** — tells Terraform where to store state (Azure Blob Storage)
2. **`providers.tf`** — configures the AzureRM provider with the subscription and features
3. **`versions.tf`** — pins provider versions to ensure reproducibility
4. **`variables.tf`** — declares all input variables with types and descriptions
5. **`terraform.tfvars`** — provides actual values (environment-specific, committed to repo)
6. **`main.tf`** — calls all modules with the right parameters
7. **`outputs.tf`** — exports values for the pipeline's StoreOutputs stage
8. **`locals.tf`** *(prod only)* — computed values like VNet config and subnet maps
9. **`data.tf`** *(prod only)* — references pre-existing shared resources (ACR, Key Vault)

---

## Provider Configuration

```hcl
# providers.tf
provider "azurerm" {
  features {}
  subscription_id = var.subscription_id
  # Authentication via ARM_* env vars set by the pipeline
}
```

Authentication in the pipeline uses environment variables injected from the `spn-credentials` variable group:

```
ARM_CLIENT_ID       = $(client-id)
ARM_CLIENT_SECRET   = $(client-secret)
ARM_SUBSCRIPTION_ID = $(subs-id)
ARM_TENANT_ID       = $(tenant-id)
```

---

## State Isolation

Each environment has its own state file in the same storage account but at a different key:

| Environment | State key |
|---|---|
| dev | `dev.terraform.tfstate` |
| qa | `qa.terraform.tfstate` |
| prod | `prod.terraform.tfstate` |

This means destroying `dev` state never touches `prod` state. The state files are not portable across subscriptions — see [remote-state.md](remote-state.md).

---

## Terraform Version

All environments pin to Terraform `1.9.5`:

```hcl
terraform {
  required_version = ">= 1.9.5"
}
```

The pipeline installs this exact version via the `TerraformInstaller@1` task.
