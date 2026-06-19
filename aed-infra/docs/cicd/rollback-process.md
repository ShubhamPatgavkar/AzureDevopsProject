# Rollback Process

## Terraform Has No Native Rollback

`terraform rollback` does not exist. The correct strategy depends on the situation:

---

## Option A — Revert the Code and Re-Apply (Preferred)

The safest rollback is a **forward fix**: revert the problematic Terraform code, push it, and let the pipeline apply the reverted state.

```bash
# Find the commit that introduced the bad change
git log --oneline -10

# Revert it
git revert <commit-hash>
git push origin feature/prod/infra
```

The prod pipeline triggers → plan shows the revert → approve → apply. Terraform restores the previous state.

**Why this is preferred:**
- Full audit trail in git history
- Goes through the same approval gate as forward changes
- Catches any secondary drift that happened between the bad apply and the revert

---

## Option B — Targeted Destroy of Specific Resources

If only a subset of resources need to be rolled back and the rest should stay:

```bash
cd environments/prod
terraform init

# See what was created
terraform state list

# Plan a targeted destroy
terraform plan -destroy \
  -target=azurerm_redis_cache.main \
  -out=tfplan-rollback

# Review the plan carefully — only the targeted resource should be destroyed
terraform apply tfplan-rollback
```

Then also remove or revert the corresponding Terraform code so the next pipeline apply does not recreate it.

> **Warning:** Never use `terraform destroy` without `-target` on prod. It will attempt to destroy everything Terraform manages.

---

## Option C — Restore from State Backup + Reapply

If the apply corrupted the Terraform state (not just the resources), restore the state backup first:

```bash
# List available backups
az storage blob list \
  --account-name staedptfstateinc001 \
  --container-name tfstate-backups \
  --query "[].name" --output table

# Download the most recent backup
az storage blob download \
  --account-name staedptfstateinc001 \
  --container-name tfstate-backups \
  --name prod.terraform.tfstate.backup.<timestamp> \
  --file prod-state-restored.json

# Upload as the active state file
az storage blob upload \
  --account-name staedptfstateinc001 \
  --container-name tfstate \
  --name prod.terraform.tfstate \
  --file prod-state-restored.json \
  --overwrite
```

Then revert the code (Option A) and re-run the pipeline.

---

## Decision Guide

```mermaid
graph TD
    START([Bad apply happened]) --> Q1{Is Terraform state\ncorrupted?}
    Q1 -->|No| Q2{Is the change\ncode-based?}
    Q1 -->|Yes| RESTORE[Option C — Restore state backup\nthen proceed to Option A]
    Q2 -->|Yes — revert code| OPT_A[Option A — git revert + pipeline]
    Q2 -->|No — targeted fix| OPT_B[Option B — terraform -target destroy\nthen fix code]
    OPT_A --> DONE[Pipeline applies revert\nState returns to previous]
    OPT_B --> DONE
    RESTORE --> DONE
```

---

## App Rollback (Out of Scope for This Repo)

Rolling back application deployments (Docker image version changes) is managed by the application pipelines, not this infra repo. The infra repo does not control which image tag the application runs — that is set in the app Helm chart values.

To roll back an app image on AKS:
```bash
kubectl rollout undo deployment/backend -n backend
kubectl rollout status deployment/backend -n backend
```
