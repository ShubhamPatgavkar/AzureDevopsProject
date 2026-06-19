# How To: Set Up Azure DevOps for aed-infra

This guide walks through every Azure DevOps object that must exist **before** any pipeline in this repo can run successfully. Follow it in order when setting up a fresh ADO project or onboarding a new team member with admin rights.

---

## Prerequisites

| Requirement | Details |
|---|---|
| Azure subscription | With Owner or Contributor + User Access Administrator rights |
| Azure DevOps organisation | Project-level admin access |
| Service Principal | Created in Entra ID with Contributor on the subscription |
| Azure CLI | `az --version` |
| Terraform state storage | `staedptfstateinc001` storage account already created |

---

## Step 1 — Create the Service Principal

The pipelines authenticate to Azure using a Service Principal. All three environments share the same SPN (`dev-az-connection`).

```bash
# Create the SPN and capture its output
az ad sp create-for-rbac \
  --name "aed-infra-pipeline-spn" \
  --role Contributor \
  --scopes /subscriptions/<YOUR_SUBSCRIPTION_ID> \
  --sdk-auth
```

Save the output — you will need `clientId`, `clientSecret`, `subscriptionId`, and `tenantId` for Step 3.

> **Minimum required roles for full functionality:**
> - `Contributor` — to create/destroy all resources
> - `User Access Administrator` — required by the AKS workload identity module to assign roles
> - `Key Vault Administrator` — if Key Vault access policies are managed via Terraform

---

## Step 2 — Create the Azure Resource Manager Service Connection

In ADO:

1. Go to **Project Settings → Service connections → New service connection**
2. Select **Azure Resource Manager → Service principal (manual)**
3. Fill in:

   | Field | Value |
   |---|---|
   | Subscription ID | Your Azure subscription ID |
   | Subscription Name | Your subscription display name |
   | Service Principal ID | `clientId` from Step 1 |
   | Service Principal Key | `clientSecret` from Step 1 |
   | Tenant ID | `tenantId` from Step 1 |
   | **Service connection name** | **`dev-az-connection`** ← must match exactly |

4. Tick **Grant access permission to all pipelines**
5. Click **Verify and save**

> The name `dev-az-connection` is hardcoded in `pipelines/templates/variables/dev.yml`, `qa.yml`, and `prod.yml` under `serviceConnection`. Do not rename it without updating all three files.

---

## Step 3 — Create the `spn-credentials` Variable Group

This group holds all secrets used by every pipeline stage.

1. Go to **Pipelines → Library → + Variable group**
2. Name it exactly: **`spn-credentials`**
3. Add the following variables (lock all as secrets):

   | Variable name | Value | Secret |
   |---|---|---|
   | `client-id` | SPN `clientId` from Step 1 | Yes |
   | `client-secret` | SPN `clientSecret` from Step 1 | Yes |
   | `subs-id` | Your Azure subscription ID | Yes |
   | `tenant-id` | Your Azure tenant ID | Yes |
   | `infracost-api-key` | API key from [infracost.io](https://www.infracost.io/) | Yes |

4. Click **Save**
5. Under **Pipeline permissions**, click the three-dot menu and grant access to **all pipelines** in the project

> `infracost-api-key` is free — register at infracost.io to get one. Without it the Infracost job will fail with an authentication error.

---

## Step 4 — Create the `prod-aks-config` Variable Group

This group is **written by the pipeline** (store-outputs stage) after a successful prod apply. You need to create the group manually first so the pipeline has permission to write to it.

1. Go to **Pipelines → Library → + Variable group**
2. Name it exactly: **`prod-aks-config`**
3. Leave it empty for now — the `StoreOutputs` stage will populate it after first prod run
4. Grant pipeline access (same as Step 3)

Variables that will be written automatically:

| Variable | Source |
|---|---|
| `AKS_CLUSTER_NAME` | `aks_cluster_name` Terraform output |
| `AKS_RESOURCE_GROUP` | `resource_group_name` Terraform output |
| `SQL_SERVER_FQDN` | `sql_server_fqdn` Terraform output |
| `SQL_DATABASE_NAME` | `sql_database_name` Terraform output |
| `KEY_VAULT_URL` | `key_vault_url` Terraform output |
| `BACKEND_CLIENT_ID` | `backend_workload_identity_client_id` Terraform output |

---

## Step 5 — Create ADO Environments

ADO Environments enable manual approval gates on the `Apply` stage and provide a deployment history per environment.

1. Go to **Pipelines → Environments → New environment**
2. Create three environments with these exact names:

   | Name | Description | Approval required |
   |---|---|---|
   | `dev` | Development environment | No (auto-deploy) |
   | `qa` | QA environment | Optional — add for gate before QA apply |
   | `prod` | Production environment | **Yes — mandatory** |

3. For the `prod` environment, add an **Approval check**:
   - Click the environment → **Approvals and checks → + Add → Approvals**
   - Add the approvers (e.g. senior engineers or team leads)
   - Set timeout to 24 hours

> The `apply.yml` template references the environment by name using the `environment:` parameter passed from each pipeline file.

---

## Step 6 — Register the Pipelines

For each pipeline YAML file, create a corresponding ADO pipeline:

1. Go to **Pipelines → New pipeline → Azure Repos Git**
2. Select the `aed-infra` repository
3. Choose **Existing Azure Pipelines YAML file**
4. Select the path and set the display name:

   | YAML file path | Suggested display name | Trigger branch |
   |---|---|---|
   | `pipelines/dev-infra-pipeline.yml` | `[DEV] Infrastructure Deploy` | `dev` |
   | `pipelines/qa-pipeline.yml` | `[QA] Infrastructure Deploy` | `dev/qa` |
   | `pipelines/prod-infra-pipeline.yml` | `[PROD] Infrastructure Deploy` | `feature/prod/infra` |
   | `Prod-Pipeline.yml` | `[PROD] Root Pipeline` | `feature/prod/infra` |
   | `pipelines/destroy-infra-pipeline.yml` | `[ALL] Destroy Infrastructure` | Manual only |

5. After creating each pipeline, go to **... → Settings** and set **YAML file path** if it wasn't picked up correctly

---

## Step 7 — Configure the Terraform Backend

The backend storage account must exist **before** any `terraform init` runs. It is not managed by Terraform itself (bootstrap problem).

```bash
# Create the resource group
az group create \
  --name rg-aedp-shared-inc-001 \
  --location northeurope

# Create the storage account
az storage account create \
  --name staedptfstateinc001 \
  --resource-group rg-aedp-shared-inc-001 \
  --location northeurope \
  --sku Standard_LRS \
  --encryption-services blob

# Create the tfstate container
az storage container create \
  --name tfstate \
  --account-name staedptfstateinc001

# Create the backup container (used by destroy pipeline)
az storage container create \
  --name tfstate-backups \
  --account-name staedptfstateinc001
```

Grant the SPN access to the storage account:

```bash
az role assignment create \
  --assignee <SPN_CLIENT_ID> \
  --role "Storage Blob Data Contributor" \
  --scope /subscriptions/<SUBSCRIPTION_ID>/resourceGroups/rg-aedp-shared-inc-001/storageAccounts/staedptfstateinc001
```

---

## Step 8 — Verify Everything Works

Run the dev pipeline manually as a smoke test:

1. Go to **Pipelines → [DEV] Infrastructure Deploy → Run pipeline**
2. Watch the stages: `FormatValidate → SecurityScan → Plan → Apply`
3. Check each stage passes — the security scan uses `softFail: true` so findings are advisory only

If the pipeline fails, common causes:

| Symptom | Likely cause |
|---|---|
| `TF003: Could not retrieve the list of available versions` | Service connection permissions wrong |
| `Error: Backend configuration changed` | Wrong backend key or storage account name |
| `could not read Username` | `persistCredentials: true` missing on checkout step |
| `infracost: authentication failed` | `infracost-api-key` not set or wrong in `spn-credentials` |
| `Error acquiring the state lock` | Previous pipeline crashed with lock held — run `terraform force-unlock` |

---

## Quick Reference — Naming Contracts

These names are hardcoded across the codebase. Changing them requires a code change.

| Object | Exact name |
|---|---|
| Service connection | `dev-az-connection` |
| Credentials variable group | `spn-credentials` |
| AKS outputs variable group | `prod-aks-config` |
| Backend storage account | `staedptfstateinc001` |
| Backend container | `tfstate` |
| Backup container | `tfstate-backups` |
| Backend resource group | `rg-aedp-shared-inc-001` |
| Dev state key | `dev.terraform.tfstate` |
| QA state key | `qa.terraform.tfstate` |
| Prod state key | `prod.terraform.tfstate` |
