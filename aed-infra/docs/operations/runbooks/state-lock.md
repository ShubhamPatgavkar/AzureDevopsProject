# Runbook: Terraform State Lock

**Severity:** Pipeline blocker  
**Symptom:** Pipeline or local command fails with `Error acquiring the state lock`

---

## Understand the Error

```
Error: Error acquiring the state lock

Lock Info:
  ID:        3b4a1cdf-9e12-4c38-a1bb-xxxxxxxxxxxx
  Path:      tfstate/prod.terraform.tfstate
  Operation: OperationTypeApply
  Who:       pipeline@agent
  Version:   1.9.5
  Created:   2026-05-27T10:15:00Z
  Info:
```

**Why this happens:** Terraform acquired a lease on the Azure Blob state file. If the pipeline was cancelled, crashed, or the agent disconnected, the lease was not released.

---

## Step 1 — Confirm the Lock is Stale

A lock from more than 10 minutes ago with no running pipeline is always stale.

Check Azure DevOps: Is any pipeline currently running against this environment? If yes — **do not unlock** — wait for it to finish.

If no pipeline is running, the lock is stale and safe to remove.

---

## Step 2 — Force Unlock

```bash
cd environments/prod   # or dev / qa

# Initialise (needed to connect to backend)
terraform init

# Remove the stale lock — the lock ID is from the error message above
terraform force-unlock 3b4a1cdf-9e12-4c38-a1bb-xxxxxxxxxxxx
```

`force-unlock` only removes the lease record. It does not change any Terraform state or Azure resources. It is safe.

---

## Step 3 — Verify

```bash
# Should succeed without lock error
terraform plan
```

Re-trigger the pipeline if the lock was from a failed pipeline run.

---

## Step 4 — Check State Integrity

If the pipeline crashed **during an apply** (not just during plan), some resources may have been partially created. After unlocking:

```bash
terraform state list         # verify expected resources are tracked
terraform plan               # check for unexpected changes or drift
```

If plan shows unexpected diffs, the apply was partially applied. Running apply again is safe — Terraform only creates/modifies resources that didn't complete.

---

## Preventing Future Lock Contention

- The pipeline uses `-lock-timeout=5m` — it waits up to 5 minutes for a lock before failing
- Never run two pipelines against the same environment simultaneously
- Never run `terraform apply` locally while a pipeline is running
- Use branch protection to prevent concurrent pipeline triggers

---

## Manual Blob Lease Check

If `terraform force-unlock` is not available (e.g. no local Terraform):

```bash
# Check if the blob has an active lease
az storage blob show \
  --account-name staedptfstateinc001 \
  --container-name tfstate \
  --name prod.terraform.tfstate \
  --query "properties.lease" \
  --output json
```

Output: `"leaseState": "leased"` means locked. `"leaseState": "available"` means unlocked.

To break the lease via CLI (last resort — only if `force-unlock` is not possible):
```bash
az storage blob lease break \
  --account-name staedptfstateinc001 \
  --container-name tfstate \
  --blob-name prod.terraform.tfstate
```
