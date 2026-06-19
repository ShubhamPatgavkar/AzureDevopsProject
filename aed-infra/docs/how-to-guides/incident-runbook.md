# Operational Runbook — aed-infra

This runbook covers the most common production incidents and recovery procedures for the AED infrastructure. Keep this document open when responding to alerts or pipeline failures.

> **Before you act on prod:** Always take a state backup first. Every procedure below that modifies state starts with a backup step.

---

## Table of Contents

- [Terraform State Lock is Stuck](#1-terraform-state-lock-is-stuck)
- [Pipeline Failed Mid-Apply (Partial Apply)](#2-pipeline-failed-mid-apply-partial-apply)
- [State File Corrupted or Accidentally Deleted](#3-state-file-corrupted-or-accidentally-deleted)
- [AKS Cluster is Unreachable](#4-aks-cluster-is-unreachable)
- [Azure SQL is Unreachable from AKS](#5-azure-sql-is-unreachable-from-aks)
- [Key Vault Access Denied](#6-key-vault-access-denied)
- [Container Registry Pull Fails](#7-container-registry-pull-fails)
- [Pipeline Security Scan Blocks Deployment](#8-pipeline-security-scan-blocks-deployment)
- [Infracost Threshold Exceeded](#9-infracost-threshold-exceeded)
- [Wrong Environment Targeted by Terraform](#10-wrong-environment-targeted-by-terraform)
- [Rollback a Prod Apply](#11-rollback-a-prod-apply)
- [Emergency Contacts and Escalation](#12-emergency-contacts-and-escalation)

---

## 1. Terraform State Lock is Stuck

**Symptom:** Pipeline or local `terraform plan/apply` fails with:
```
Error: Error acquiring the state lock
Lock Info:
  ID: <lock-id>
  Operation: OperationTypePlan
  Path: ...
```

**Cause:** A previous pipeline crashed or was cancelled while holding the state lock. The lock is stored as a blob lease on Azure Blob Storage.

**Recovery:**

```bash
# Step 1 — identify the lock ID from the error message above
LOCK_ID="<lock-id-from-error>"

# Step 2 — navigate to the affected environment
cd environments/prod   # or dev / qa

# Step 3 — initialise (uses existing backend config)
terraform init

# Step 4 — force-unlock (safe — it only removes the lease record)
terraform force-unlock $LOCK_ID
```

Verify the lock is gone by re-running `terraform plan`. If it fails again, check the Azure portal: **Storage account → Containers → tfstate** and look for a `.tflock` file. Delete it manually if present.

---

## 2. Pipeline Failed Mid-Apply (Partial Apply)

**Symptom:** The `Apply` stage turned red partway through. Some resources were created, others were not. The state file is partially updated.

**Why this is recoverable:** Terraform state is updated incrementally per resource. Resources that were successfully created are tracked. Re-running apply will only attempt the remaining resources.

**Recovery:**

1. Do **not** run the destroy pipeline — you will lose what was successfully created
2. Fix the root cause of the failure (e.g. quota limit, permission error, name conflict)
3. Re-trigger the pipeline — it will resume from where it stopped
4. If the pipeline cannot be re-triggered cleanly, run locally:

```bash
cd environments/prod
terraform init
terraform plan -out=tfplan-recovery
terraform apply tfplan-recovery
```

**Check what partially applied:**

```bash
terraform state list
# Compare against expected resources in main.tf
```

---

## 3. State File Corrupted or Accidentally Deleted

**Symptom:** `terraform init` or `terraform plan` fails with state parsing errors, or the state file is missing from the storage container.

**Step 1 — Check the backup container first**

The destroy pipeline writes backups to the `tfstate-backups` container. Check the Azure portal:

```
Storage account: staedptfstateinc001
Container:       tfstate-backups
Files:           dev.terraform.tfstate.backup.<timestamp>
                 qa.terraform.tfstate.backup.<timestamp>
                 prod.terraform.tfstate.backup.<timestamp>
```

**Step 2 — Restore from backup**

```bash
# Download the most recent backup
az storage blob download \
  --account-name staedptfstateinc001 \
  --container-name tfstate-backups \
  --name prod.terraform.tfstate.backup.<timestamp> \
  --file prod.terraform.tfstate.restored

# Upload it as the active state file
az storage blob upload \
  --account-name staedptfstateinc001 \
  --container-name tfstate \
  --name prod.terraform.tfstate \
  --file prod.terraform.tfstate.restored \
  --overwrite
```

**Step 3 — Verify consistency**

```bash
cd environments/prod
terraform init
terraform plan
# If plan shows no changes, the state is consistent with real Azure resources
# If plan shows unexpected changes, some drift has occurred — review carefully before applying
```

**Step 4 — If no backup exists (worst case)**

Use `terraform import` to rebuild state from existing Azure resources. This is time-consuming — document each resource ID from the Azure portal and import them one by one. Refer to the [Terraform Registry](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs) for the import syntax per resource type.

---

## 4. AKS Cluster is Unreachable

**Symptom:** `kubectl` commands time out, Azure portal shows the cluster as stopped or failed, or node pools show unhealthy nodes.

**Step 1 — Check cluster state**

```bash
az aks show \
  --name aks-prod-public \
  --resource-group <prod-resource-group> \
  --query "provisioningState"
```

**Step 2 — If cluster is stopped, start it**

```bash
az aks start \
  --name aks-prod-public \
  --resource-group <prod-resource-group>
```

**Step 3 — If node pool has unhealthy nodes**

```bash
# Get kubeconfig
az aks get-credentials \
  --name aks-prod-public \
  --resource-group <prod-resource-group>

# Check node status
kubectl get nodes -o wide

# Cordon and drain a bad node
kubectl cordon <node-name>
kubectl drain <node-name> --ignore-daemonsets --delete-emptydir-data

# Delete the node — AKS will recreate it automatically via VMSS
kubectl delete node <node-name>
```

**Step 4 — If node pool is completely gone**

Run the prod pipeline again — Terraform will detect the missing node pool and recreate it. The state file tracks the node pools.

**Step 5 — Get credentials for the current cluster (if kubeconfig is stale)**

```bash
az aks get-credentials \
  --name aks-prod-public \
  --resource-group <prod-resource-group> \
  --overwrite-existing
```

---

## 5. Azure SQL is Unreachable from AKS

**Symptom:** Application pods log `Cannot open server... The server was not found or was not accessible` or connection timeouts to the SQL FQDN.

**Likely causes and checks:**

| Check | Command |
|---|---|
| SQL server running | `az sql server show --name my-prod-sql-server --resource-group <rg> --query "state"` |
| Private endpoint exists | `az network private-endpoint show --name pe-my-prod-sql-server --resource-group <rg>` |
| Private DNS zone linked to VNet | Azure portal → Private DNS Zones → `privatelink.database.windows.net` → Virtual network links |
| Pod can resolve DNS | `kubectl exec -it <pod> -- nslookup my-prod-sql-server.database.windows.net` |
| NSG not blocking | Check NSGs on `snet-private-endpoint` subnet |

**If the private endpoint DNS is not resolving:**

```bash
# The DNS zone must be linked to the prod VNet
az network private-dns link vnet show \
  --resource-group <rg> \
  --zone-name "privatelink.database.windows.net" \
  --name <link-name>
```

If the link is missing, run `terraform plan` — Terraform will detect the drift and re-create the link on the next apply.

**If the SQL server is paused or stopped:**

Azure SQL Basic/Standard tiers do not auto-pause, but if it was manually stopped:

```bash
# Resume is not available via CLI for Standard tier — use Azure Portal
# Navigate: SQL Server → Databases → Start
```

---

## 6. Key Vault Access Denied

**Symptom:** AKS workloads log `(Forbidden) Caller is not authorized` when accessing Key Vault secrets, or Terraform plan fails with Key Vault permission errors.

**Workload Identity chain (prod):**

```
AKS Pod → Kubernetes Service Account (annotated with Client ID)
       → Federated Credential in Entra ID
       → Managed Identity
       → Key Vault Role Assignment (Key Vault Secrets User)
```

**Step 1 — Verify the Managed Identity exists and has the role**

```bash
# Get the client ID from the prod-aks-config variable group or Terraform output
terraform -chdir=environments/prod output backend_workload_identity_client_id

# Check the role assignment
az role assignment list \
  --assignee <managed-identity-client-id> \
  --scope /subscriptions/<sub-id>/resourceGroups/<rg>/providers/Microsoft.KeyVault/vaults/<kv-name>
```

**Step 2 — Verify the Federated Credential**

```bash
az identity federated-credential list \
  --identity-name <managed-identity-name> \
  --resource-group <rg>
```

The `subject` must match `system:serviceaccount:<namespace>:<service-account-name>`.

**Step 3 — Verify the Service Account annotation in Kubernetes**

```bash
kubectl get serviceaccount <service-account-name> -n <namespace> -o yaml
# Look for: azure.workload.identity/client-id annotation
```

If any of these are missing, re-run the Terraform apply — the `workload_identity.tf` and `roles.tf` files in the `aks` module manage this chain.

---

## 7. Container Registry Pull Fails

**Symptom:** AKS pods stuck in `ImagePullBackOff` or `ErrImagePull`.

**Step 1 — Verify the ACR is attached to AKS**

```bash
az aks check-acr \
  --name aks-prod-public \
  --resource-group <rg> \
  --acr acrsharedinc001.azurecr.io
```

**Step 2 — Check the AcrPull role assignment**

```bash
az role assignment list \
  --scope /subscriptions/<sub-id>/resourceGroups/<rg>/providers/Microsoft.ContainerRegistry/registries/acrsharedinc001 \
  --query "[?roleDefinitionName=='AcrPull']"
```

**Step 3 — Check the image exists**

```bash
az acr repository show-tags \
  --name acrsharedinc001 \
  --repository aed-backend
```

If the image tag doesn't exist, the app pipeline needs to push it first before the infra pipeline's AKS deployment can reference it.

---

## 8. Pipeline Security Scan Blocks Deployment

**Symptom:** The `SecurityScan` stage fails and blocks `Plan`/`Apply` from running.

**Current config:** All environments run with `softFail: true`, meaning security scan results are **advisory only** — they publish findings to the pipeline UI but do not block progress.

If this stage is blocking (i.e. `softFail: false` has been set), do the following:

**Step 1 — Read the findings**

Go to the pipeline run → `SecurityScan` stage → download the `checkov-report` or `tfsec-report` artifact.

**Step 2 — Categorise findings**

| Severity | Action |
|---|---|
| CRITICAL | Fix before merging — no exceptions |
| HIGH | Fix or add a documented suppression with justification |
| MEDIUM/LOW | Fix in next sprint or suppress with comment |

**Step 3 — Suppress an accepted risk in Checkov**

Add an inline suppression comment to the Terraform resource:

```hcl
resource "azurerm_sql_server" "main" {
  # checkov:skip=CKV_AZURE_23: Audit logs managed via diagnostic settings, not native SQL auditing
  ...
}
```

**Step 4 — Suppress an accepted risk in tfsec**

```hcl
resource "azurerm_storage_account" "tfstate" {
  #tfsec:ignore:azure-storage-queue-services-logging-enabled
  ...
}
```

After adding suppressions, re-run the pipeline — the finding will no longer appear.

---

## 9. Infracost Threshold Exceeded

**Symptom:** Pipeline fails at `Infracost` job with `Monthly cost exceeds threshold`.

**Current config:** `monthlyThreshold: 0` — the threshold is disabled. This section applies if a threshold is later enabled.

**Step 1 — Review the cost report**

Download the `infracost-report` HTML artifact from the pipeline run. It shows a line-by-line breakdown of what changed.

**Step 2 — Identify the expensive change**

Common high-cost resources:
- AKS node pool size increase (VM SKU change)
- Adding a second node pool
- SQL tier upgrade (S1 → S2 etc.)
- Adding a new private endpoint (hourly billing)

**Step 3 — Options**

- Use a smaller SKU for non-prod environments
- Split the change across two PRs so each stays under threshold
- Raise the threshold in `pipelines/templates/variables/<env>.yml` if the cost is justified and approved

---

## 10. Wrong Environment Targeted by Terraform

**Symptom:** A plan or apply is running against the wrong environment (e.g. `prod` when you meant `dev`).

**Why this is hard to do accidentally:** Each pipeline YAML hard-codes its `workingDirectory` (e.g. `environments/prod`) via the variable template. The backend key is also environment-specific (`prod.terraform.tfstate`).

**If running locally** — always confirm before applying:

```bash
# Always check which backend you are connected to
terraform state list | head -5

# Check the workspace directory
pwd
# Must be environments/dev, environments/qa, or environments/prod
```

**If you applied to the wrong environment:**

1. **Do not run destroy** — that will delete real resources
2. Run `terraform plan` on the correct environment to see the actual diff
3. The wrongly-applied resources will show as extras in the correct environment's state — remove them with `terraform state rm <resource-address>` after verifying they are harmless
4. The correct way to remove the accidentally created resources is to plan and apply on the environment where they were created, with the resource removed from the config

---

## 11. Rollback a Prod Apply

Terraform does not have a native rollback command. The correct approach is a forward fix.

**Option A — Revert the code and re-apply (preferred)**

```bash
# On your local branch
git revert HEAD
git push
# Run the prod pipeline — it will apply the reverted state
```

**Option B — Targeted destroy of specific resources**

If only a subset of resources need to be rolled back:

```bash
cd environments/prod
terraform init
terraform plan -destroy -target=<resource-address> -out=tfplan-rollback
# Review the plan carefully
terraform apply tfplan-rollback
```

**Option C — Restore from state backup and re-apply**

If the state was corrupted by the bad apply, restore from backup (see [Section 3](#3-state-file-corrupted-or-accidentally-deleted)), then revert the code, and re-run the pipeline.

> **Never use `terraform destroy` without the `-target` flag on prod.** It will attempt to destroy all managed resources.

---

## 12. Emergency Contacts and Escalation

Update this table with your actual team contacts.

| Role | Responsibility | Contact |
|---|---|---|
| Infrastructure Lead | Terraform, pipelines, Azure architecture | — |
| Azure Subscription Owner | Billing, quota, policy | — |
| AKS On-call | Cluster health, workload identity | — |
| ADO Admin | Pipeline permissions, variable groups | — |

**Useful Azure portal links:**

| Resource | Portal path |
|---|---|
| AKS cluster | Resource groups → prod RG → `aks-prod-public` |
| SQL server | Resource groups → prod RG → `my-prod-sql-server` |
| Key Vault | Resource groups → prod RG → Key Vault |
| ACR | Resource groups → shared RG → `acrsharedinc001` |
| State storage | `rg-aedp-shared-inc-001` → `staedptfstateinc001` |
| Pipeline runs | Azure DevOps → Pipelines → `[PROD] Infrastructure Deploy` |

**Useful commands — quick diagnostics:**

```bash
# Check all AKS node status
kubectl get nodes -o wide

# Check all pod status across all namespaces
kubectl get pods -A

# Check recent Terraform state
cd environments/prod && terraform state list

# Check who holds the state lock
az storage blob show \
  --account-name staedptfstateinc001 \
  --container-name tfstate \
  --name prod.terraform.tfstate \
  --query "properties.lease"
```
