# Remote State

## Why Remote State

Terraform state tracks every resource it manages. In a team environment with CI/CD:
- State must be stored centrally so every pipeline run and every developer sees the same state
- State must be locked during operations to prevent concurrent modifications corrupting it
- State must be versioned and backed up for disaster recovery

This project uses **Azure Blob Storage** as the Terraform backend — the native choice for Azure-hosted infrastructure.

---

## Backend Configuration

Each environment declares its backend in `backend.tf`:

```hcl
# environments/prod/backend.tf
terraform {
  backend "azurerm" {
    resource_group_name  = "rg-aedp-shared-inc-001"
    storage_account_name = "staedptfstateinc001"
    container_name       = "tfstate"
    key                  = "prod.terraform.tfstate"
  }
}
```

| Parameter | Value |
|---|---|
| Storage account | `staedptfstateinc001` |
| Resource group | `rg-aedp-shared-inc-001` |
| Container (active state) | `tfstate` |
| Container (backups) | `tfstate-backups` |
| Dev state key | `dev.terraform.tfstate` |
| QA state key | `qa.terraform.tfstate` |
| Prod state key | `prod.terraform.tfstate` |

---

## Bootstrap

The state storage account is **not managed by Terraform** — it must exist before any `terraform init` can run (the bootstrap problem). Create it once using the Azure CLI:

```bash
# Resource group
az group create \
  --name rg-aedp-shared-inc-001 \
  --location northeurope

# Storage account
az storage account create \
  --name staedptfstateinc001 \
  --resource-group rg-aedp-shared-inc-001 \
  --location northeurope \
  --sku Standard_LRS \
  --encryption-services blob \
  --min-tls-version TLS1_2 \
  --allow-blob-public-access false

# Containers
az storage container create \
  --name tfstate \
  --account-name staedptfstateinc001

az storage container create \
  --name tfstate-backups \
  --account-name staedptfstateinc001
```

Then grant the Service Principal access:

```bash
az role assignment create \
  --assignee <SPN_CLIENT_ID> \
  --role "Storage Blob Data Contributor" \
  --scope /subscriptions/<SUBSCRIPTION_ID>/resourceGroups/rg-aedp-shared-inc-001/providers/Microsoft.Storage/storageAccounts/staedptfstateinc001
```

---

## State Locking

Azure Blob Storage implements state locking via **blob leases**. When `terraform plan` or `terraform apply` starts, it acquires a lease on the state blob. No other operation can modify state while the lease is held.

The pipeline uses `-lock-timeout=5m` — if a lock is already held, Terraform waits up to 5 minutes before failing. This handles brief overlaps between pipeline runs gracefully.

**If a pipeline crashes and leaves a stuck lock:**

```bash
cd environments/<env>
terraform init
terraform force-unlock <lock-id>   # lock ID is shown in the error message
```

---

## State Backups

The destroy pipeline writes a timestamped copy of the state to `tfstate-backups` before executing any destroy operation. This provides a safety net for accidental destruction.

```
tfstate-backups/
├── dev.terraform.tfstate.backup.2026-01-15T10-30-00
├── qa.terraform.tfstate.backup.2026-01-15T11-00-00
└── prod.terraform.tfstate.backup.2026-05-01T02-00-00
```

To restore from backup, see [../../operations/runbooks/state-lock.md](../../operations/runbooks/state-lock.md).

---

## Cross-Subscription Migration

State files contain Azure resource IDs which include the subscription ID. **State files are not portable across subscriptions.** When the project was migrated to a new subscription (due to credit exhaustion), all three environments had to be:

1. Re-bootstrapped (new storage account in new subscription)
2. State files started fresh (empty state in new subscription)
3. All pipelines re-run to recreate resources from scratch

See [../../explanation/engineering-decisions.md](../../explanation/engineering-decisions.md) for the full migration story.

---

## Useful State Commands

```bash
# List all resources in state
terraform state list

# Inspect a specific resource
terraform state show azurerm_kubernetes_cluster.main

# Remove a resource from state without destroying it
terraform state rm <resource-address>

# Import an existing Azure resource into state
terraform import azurerm_resource_group.main /subscriptions/<sub>/resourceGroups/<name>

# Detect drift (refresh state without planning changes)
terraform plan -refresh-only
```
