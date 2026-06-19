# Environment Strategy

## Three-Environment Model

The platform runs three fully isolated environments: **dev**, **qa**, and **prod**. Each has its own:
- Azure resource group
- Virtual network and subnets
- Terraform state file
- Azure DevOps pipeline
- Separate resources (not shared between environments)

```mermaid
graph LR
    DEV["dev<br/>Developer iteration<br/>North Europe<br/>App Service P1v3"] -->|pipeline promote| QA
    QA["qa<br/>Pre-release validation<br/>North Europe<br/>App Service P1v3"] -->|pipeline promote| PROD
    PROD["prod<br/>Live traffic<br/>Central India<br/>AKS Standard"]
```

---

## Environment Comparison

| Property | dev | qa | prod |
|---|---|---|---|
| Region | North Europe | North Europe | Central India |
| Compute | App Service (P1v3) | App Service (P1v3) | AKS Standard |
| Kubernetes | No | No | v1.35.4 |
| VNet CIDR | `10.0.0.0/16` | `10.1.0.0/16` | `10.30.0.0/16` |
| SQL SKU | S1 | S1 | S1 |
| SQL public access | Disabled | Disabled | Disabled |
| Log retention | 30 days | 30 days | 90 days |
| Container Insights | No | No | Yes |
| Security LA Solution | No | No | Yes |
| Security scan mode | Advisory (softFail) | Advisory (softFail) | Advisory (softFail) |
| Pipeline apply approval | Auto | Auto | Manual gate |
| State key | `dev.terraform.tfstate` | `qa.terraform.tfstate` | `prod.terraform.tfstate` |
| Pipeline trigger branch | `dev` | `dev/qa` | `feature/prod/infra` |

---

## Why Different Compute per Environment

**Dev and QA use App Service** because:
- Faster deployment iteration (no cluster provisioning overhead)
- Lower cost — P1v3 App Service is cheaper than AKS Standard with two node pools
- Simpler mental model for developers not focused on Kubernetes
- Most application bugs are caught at the code/logic level, not the orchestration level

**Prod uses AKS** because:
- Container orchestration, autoscaling, and pod-level isolation are required for production traffic
- Workload Identity (OIDC) provides secretless access to Key Vault — a stronger security posture
- Rolling deployments and pod disruption budgets ensure zero-downtime releases
- Container Insights and Calico NetworkPolicy provide production-grade observability and network control

---

## Shared Resources

These resources are **shared across all environments** and live in `rg-aedp-shared-inc-001`:

| Resource | Name | Used by |
|---|---|---|
| Azure Container Registry | `acrsharedinc001` | All environments pull images from here |
| Azure Key Vault | `aed-prod-key-vault` | Shared Key Vault for secrets (SQL passwords, etc.) |
| Terraform state storage | `staedptfstateinc001` | State for all three environments |

Shared resources are referenced in prod via **data sources** in `environments/prod/data.tf`:

```hcl
data "azurerm_container_registry" "shared" {
  name                = var.existing_acr_name                # "acrsharedinc001"
  resource_group_name = var.existing_acr_resource_group      # "rg-aedp-shared-inc-001"
}
```

This means Terraform reads their current state but does not manage them — deleting the prod environment will not delete the shared ACR or Key Vault.

---

## Environment Promotion Flow

Code and infrastructure changes follow this path:

```
1. Developer creates feature branch off dev
2. Terraform changes validated locally (terraform plan)
3. PR merged to dev branch
4. dev-infra-pipeline triggers automatically → applies to dev environment
5. Application tested in dev
6. PR merged to qa branch
7. qa-pipeline triggers → applies to qa environment
8. QA sign-off received
9. PR opened to feature/prod/infra
10. prod-infra-pipeline triggers → validate + security scan + plan
11. Manual approval gate in Azure DevOps environment approval
12. Apply to prod
```

---

## Adding a New Environment

See the how-to guide: [../../how-to-guides/add-new-environment.md](../../how-to-guides/add-new-environment.md).

The key steps are:
1. Create `environments/<new-env>/` directory with all required files
2. Create a variable template in `pipelines/templates/variables/<new-env>.yml`
3. Create a pipeline YAML referencing the template
4. Register the pipeline in Azure DevOps
5. Create the ADO Environment for approval gating
