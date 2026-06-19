# Azure Container Registry Setup

## Overview

A single Azure Container Registry (ACR) serves all three environments. It is a **shared resource** — it is not created per environment and is not managed by any of the environment Terraform configs.

| Property | Value |
|---|---|
| Registry name | `acrsharedinc001` |
| Login server | `acrsharedinc001.azurecr.io` |
| Resource group | `rg-aedp-shared-inc-001` |
| Referenced as | Data source in `environments/prod/data.tf` |
| Module | `modules/acr` |

---

## Why a Shared Registry

- Docker images are built and pushed by the **application pipelines** (separate repos), not the infra pipeline
- One registry for all environments reduces image management overhead
- Tags distinguish environment versions: `aed-frontend:dev-latest`, `aed-backend:v1.2.3`
- AcrPull grants are per-environment (each environment's identity gets pull access independently)

---

## Image Naming Convention

```
acrsharedinc001.azurecr.io/<service>:<tag>

Examples:
  acrsharedinc001.azurecr.io/aed-frontend:v1
  acrsharedinc001.azurecr.io/aed-backend:v1
  acrsharedinc001.azurecr.io/aed-frontend:dev-latest
```

Dev and QA App Service configurations reference specific image tags in `terraform.tfvars`:

```hcl
frontend_docker_image = "acrsharedinc001.azurecr.io/aed-frontend:v1"
backend_docker_image  = "acrsharedinc001.azurecr.io/aed-backend:v1"
```

`DOCKER_ENABLE_CI = "true"` is set on all App Service Web Apps so that when the app pipeline pushes a new image with the same tag, App Service automatically restarts and pulls the new image.

---

## AKS Pull Access

In prod, the AKS Managed Identity is granted `AcrPull` on the registry via `modules/aks/roles.tf`:

```hcl
resource "azurerm_role_assignment" "acr_pull" {
  scope                = data.azurerm_container_registry.shared.id
  role_definition_name = "AcrPull"
  principal_id         = azurerm_kubernetes_cluster.main.kubelet_identity[0].object_id
}
```

This allows AKS to pull images without imagePullSecrets. No credentials are stored in the cluster.

---

## Checking Image Tags

```bash
# List all tags for a repository
az acr repository show-tags \
  --name acrsharedinc001 \
  --repository aed-backend \
  --output table

# List all repositories
az acr repository list --name acrsharedinc001 --output table
```

---

## Troubleshooting Pull Failures

| Symptom | Fix |
|---|---|
| `ImagePullBackOff` in AKS | `az aks check-acr --name aks-prod-public --resource-group rg-prod-infra --acr acrsharedinc001.azurecr.io` |
| AcrPull role missing | Run `terraform plan` — Terraform will detect and restore the role assignment |
| Image tag not found | Push the correct tag via the app pipeline first |
| App Service not updating | Check `DOCKER_ENABLE_CI = "true"` is in app settings; trigger a manual restart |
