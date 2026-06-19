# Dev Environment

**Purpose:** Development and integration testing  
**Location:** North Europe  
**Compute:** Azure App Service (P1v3)

---

## Configuration

Source: `environments/dev/terraform.tfvars`

| Variable | Value |
|---|---|
| `project_code` | `aedp` |
| `instance` | `002` |
| `location` | `northeurope` |
| `resource_group_name` | (derived from naming convention) |

### Networking

| Resource | CIDR |
|---|---|
| VNet | `10.0.0.0/16` |
| Frontend subnet | `10.0.1.0/24` |
| Backend subnet | `10.0.2.0/24` |
| Private endpoints subnet | `10.0.3.0/24` |

### App Service

| Resource | Value |
|---|---|
| App Service Plan | `asp-webapp-dev-001` (P1v3) |
| Frontend App | `app-frontend-dev-002` |
| Backend App | `app-backend-dev-002` |
| Frontend image | `acrsharedinc001.azurecr.io/aed-frontend:v1` |
| Backend image | `acrsharedinc001.azurecr.io/aed-backend:v1` |

### SQL

| Resource | Value |
|---|---|
| SQL Server | `sql-webapp-dev-001` |
| Database | `sqldb-webapp-dev` |
| SKU | S1 (Standard) |
| Public access | Disabled |
| TLS | 1.2 minimum |

### Monitoring

| Resource | Value |
|---|---|
| App Insights sampling | 50% |
| Log retention | 30 days |
| Container Insights | Disabled |

### Shared Resources (referenced, not managed)

| Resource | Name | Resource Group |
|---|---|---|
| ACR | `acrsharedinc001` | `rg-aedp-shared-inc-001` |
| Key Vault | `aed-prod-key-vault` | `rg-aedp-shared-inc-001` |

---

## Backend State

| Setting | Value |
|---|---|
| Storage account | `staedptfstateinc001` |
| Container | `tfstate` |
| State key | `dev.terraform.tfstate` |

---

## Pipeline

Pipeline: `pipelines/dev-infra-pipeline.yml`  
Variables: `pipelines/templates/variables/dev.yml`  
Service connection: `dev-az-connection`

---

## Key Differences from Prod

| Aspect | Dev | Prod |
|---|---|---|
| Compute | App Service P1v3 | AKS Standard |
| Scaling | Fixed (no autoscaler) | VMSS node pools |
| Workload Identity | App Service Managed Identity | AKS OIDC Workload Identity |
| Monitoring | App Insights 50% sampling | App Insights 100% + Container Insights |
| Log retention | 30 days | 90 days |
| Private endpoint DNS | Requires `WEBSITE_DNS_SERVER = 168.63.129.16` | Handled by Azure CNI/DNS |

---

## Running the Dev Pipeline

1. Push a commit to the `dev` branch (or trigger manually in ADO)
2. Stages: Validate → SecurityScan → Plan → Apply → StoreOutputs
3. Outputs are stored as ADO variable group `prod-aks-config` (naming is shared across environments)

## Accessing Dev Resources

```bash
# App Service logs
az webapp log tail \
  --name app-backend-dev-002 \
  --resource-group <rg-name>

# SQL connectivity test (from your machine — requires firewall exception or VPN)
# Note: public access is disabled; connect via private endpoint or bastion
```
