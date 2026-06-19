# Azure DevOps Pipelines Setup

This document covers all Azure DevOps objects that must exist for the pipelines to run. For step-by-step setup instructions see [../onboarding/local-setup.md](../onboarding/local-setup.md).

---

## Service Connection

All three environments share one service connection:

| Property | Value |
|---|---|
| Name | **`dev-az-connection`** (exact — hardcoded in variable templates) |
| Type | Azure Resource Manager — Service Principal (manual) |
| Scope | Subscription-level |
| SPN permissions | Contributor + User Access Administrator + Key Vault Administrator |

---

## Variable Groups

### `spn-credentials`

Shared by all pipelines. All variables are secret.

| Variable | Description |
|---|---|
| `client-id` | SPN Application (Client) ID |
| `client-secret` | SPN client secret |
| `subs-id` | Azure Subscription ID |
| `tenant-id` | Azure Tenant ID |
| `infracost-api-key` | API key from infracost.io (free registration) |

### `prod-aks-config`

Written by the `StoreOutputs` stage after prod apply. Create the group manually first (empty); the pipeline populates it.

| Variable | Source Terraform output |
|---|---|
| `AKS_CLUSTER_NAME` | `aks_cluster_name` |
| `AKS_RESOURCE_GROUP` | `resource_group_name` |
| `SQL_SERVER_FQDN` | `sql_server_fqdn` |
| `SQL_DATABASE_NAME` | `sql_database_name` |
| `KEY_VAULT_URL` | `key_vault_url` |
| `BACKEND_CLIENT_ID` | `backend_workload_identity_client_id` |

---

## Environment Variable Templates

Each environment has a variable template file:

| Template | File |
|---|---|
| Dev | `pipelines/templates/variables/dev.yml` |
| QA | `pipelines/templates/variables/qa.yml` |
| Prod | `pipelines/templates/variables/prod.yml` |

All templates set the same variables:

| Variable | Dev value | QA value | Prod value |
|---|---|---|---|
| `environment` | `dev` | `qa` | `prod` |
| `workingDirectory` | `environments/dev` | `environments/qa` | `environments/prod` |
| `terraformVersion` | `1.9.5` | `1.9.5` | `1.9.5` |
| `azureRegion` | `northeurope` | `northeurope` | (Central India, set in tfvars) |
| `backendStorageAccount` | `staedptfstateinc001` | `staedptfstateinc001` | `staedptfstateinc001` |
| `backendContainerName` | `tfstate` | `tfstate` | `tfstate` |
| `backendStateKey` | `dev.terraform.tfstate` | `qa.terraform.tfstate` | `prod.terraform.tfstate` |
| `backendResourceGroup` | `rg-aedp-shared-inc-001` | `rg-aedp-shared-inc-001` | `rg-aedp-shared-inc-001` |
| `backupContainerName` | `tfstate-backups` | `tfstate-backups` | `tfstate-backups` |
| `serviceConnection` | `dev-az-connection` | `dev-az-connection` | `dev-az-connection` |

---

## ADO Environments

| ADO Environment name | Approval required | Used by |
|---|---|---|
| `dev` | No | `apply.yml` in dev pipeline |
| `qa` | Optional | `apply.yml` in QA pipeline |
| `prod` | **Yes — mandatory** | `apply.yml` in prod pipeline |

Configure approval in ADO: **Pipelines → Environments → prod → Approvals and checks → + Add → Approvals**

---

## Pipeline Registration

| Display name | YAML file | Trigger |
|---|---|---|
| `[DEV] Infrastructure Deploy` | `pipelines/dev-infra-pipeline.yml` | Branch: `dev` |
| `[QA] Infrastructure Deploy` | `pipelines/qa-pipeline.yml` | Branch: `dev/qa` |
| `[PROD] Infrastructure Deploy` | `pipelines/prod-infra-pipeline.yml` | Branch: `feature/prod/infra` |
| `[PROD] Root Pipeline` | `Prod-Pipeline.yml` | Branch: `feature/prod/infra` |
| `[ALL] Destroy Infrastructure` | `pipelines/destroy-infra-pipeline.yml` | Manual only |

---

## Stage Template Parameters

### security-scan.yml

| Parameter | Type | Default | Description |
|---|---|---|---|
| `workingDirectory` | string | — | Terraform working directory |
| `softFail` | boolean | `true` | If false, findings fail the pipeline |
| `monthlyThreshold` | number | `0` | INR monthly cost limit (0 = disabled) |

### plan.yml / apply.yml

| Parameter | Type | Description |
|---|---|---|
| `workingDirectory` | string | Terraform working directory |
| `terraformVersion` | string | Terraform version to install |
| `environment` | string | ADO Environment name for approval gate |

### store-outputs.yml

| Parameter | Type | Description |
|---|---|---|
| `workingDirectory` | string | Terraform working directory |
| `terraformVersion` | string | Terraform version |
| `variableGroupName` | string | ADO variable group to write to |
