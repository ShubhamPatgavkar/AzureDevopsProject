# QA Environment

**Purpose:** Quality assurance and pre-production validation  
**Location:** North Europe  
**Compute:** Azure App Service (P1v3)

---

## Configuration

Source: `environments/qa/terraform.tfvars`

The QA environment mirrors dev in infrastructure type but uses separate resources and a separate VNet address space.

### Networking

| Resource | CIDR |
|---|---|
| VNet | `10.1.0.0/16` |
| Frontend subnet | `10.1.1.0/24` |
| Backend subnet | `10.1.2.0/24` |
| Private endpoints subnet | `10.1.3.0/24` |

### App Service

QA uses the same P1v3 App Service plan tier as dev. Resources are named with a QA identifier.

### SQL

| Resource | Value |
|---|---|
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
| State key | `qa.terraform.tfstate` |

---

## Pipeline

Pipeline: `pipelines/qa-pipeline.yml`  
Variables: `pipelines/templates/variables/qa.yml`  
Service connection: `dev-az-connection`

---

## QA vs Dev Differences

QA and dev are nearly identical in infrastructure configuration. The primary differences are:

| Aspect | Dev | QA |
|---|---|---|
| VNet CIDR | `10.0.0.0/16` | `10.1.0.0/16` |
| Resource names | `-dev-` suffix | `-qa-` suffix |
| Pipeline trigger | `dev` branch | `qa` branch |
| Purpose | Feature development | Pre-production validation |

Both share the same App Service plan tier (P1v3) and SQL SKU (S1). QA is not a scaled-down prod — it is a separate isolated environment that uses the same compute tier as dev to keep costs low.

---

## QA Testing Policy

Before promoting to prod:

1. All changes must pass the QA pipeline (all 5 stages)
2. Application team runs regression tests in QA
3. Security scan results reviewed — no new HIGH findings introduced
4. Infracost report reviewed — no unexpected cost increase

See [../cicd/release-process.md](../cicd/release-process.md) for the full promotion checklist.

---

## Accessing QA Resources

```bash
# App Service logs
az webapp log tail \
  --name app-backend-qa-<instance> \
  --resource-group <rg-name>

# SQL: same access pattern as dev — no public access, connect via private endpoint
```
