# How-To: Run the Destroy Pipeline Safely

> **Goal:** Safely tear down infrastructure for a specific environment using the enterprise destroy pipeline — with state backup, dry-run validation, and full audit trail.

---

## Overview

The destroy pipeline (`pipelines/destroy-infra-pipeline.yml`) is a **manual-only, multi-confirmation** pipeline designed to prevent accidental infrastructure deletion. It requires explicit input at every stage.

```mermaid
flowchart TD
    A[Trigger Manually<br/>in Azure DevOps] --> B[Stage 1: Validate Inputs<br/>Confirmations + Reason]
    B -->|All checks pass| C[Stage 2: Backup State<br/>Copies tfstate to tfstate-backups]
    C --> D[Stage 3: Plan Destroy<br/>terraform plan -destroy]
    D -->|dryRun=true| E[Stage 5: Dry-Run Summary<br/>No resources deleted]
    D -->|dryRun=false| F[Stage 4: Execute Destroy<br/>terraform destroy]
    B -->|Any check fails| G[Pipeline Fails<br/>Nothing happens]
```

---

## When to Use This

- Tearing down a dev or qa environment to save costs.
- Decommissioning a deprecated environment.
- Starting fresh after a broken state.
- **Never** run this on prod without explicit stakeholder sign-off.

---

## Step 1 — Always Do a Dry Run First

1. Open Azure DevOps and navigate to **Pipelines**.
2. Find **destroy-infra-pipeline** and click **Run pipeline**.
3. Fill in the parameters:

| Parameter | Value for Dry Run |
|---|---|
| Target Environment | `dev` (or your target) |
| Type the environment name EXACTLY | `dev` |
| Type "DESTROY" in capital letters | `DESTROY` |
| Reason for destruction | A clear business reason (required for audit) |
| Dry Run | **Checked (true)** |
| Backup State | **Checked (true)** |

4. Click **Run**.

The pipeline will:
- Validate your inputs.
- Back up the state file to the `tfstate-backups` container.
- Generate a destroy plan and publish it as an artifact.
- **Not destroy anything.**

---

## Step 2 — Review the Destroy Plan Artifact

After the dry run:

1. Open the completed pipeline run.
2. Go to the **Artifacts** tab.
3. Download `destroy-plan-readable-<environment>`.
4. Review every resource marked `will be destroyed`.

Ask yourself:
- Are there any resources you did **not** expect to see?
- Are there dependent resources in other environments that might be affected?
- Is the state backed up successfully?

---

## Step 3 — Execute the Actual Destroy

Only after reviewing the dry-run plan:

1. Run the pipeline again with **identical parameters** except:
   - Set **Dry Run** to **Unchecked (false)**.

2. The pipeline will now proceed through all stages and call `terraform destroy`.

3. Azure DevOps Environment protection gates (if configured) will pause for a manual approval before `ExecuteDestroy` runs.

---

## Step 4 — Verify Destruction

After the pipeline completes:

1. Open the Azure Portal.
2. Confirm the target resource group is deleted or empty.
3. Confirm no orphaned resources remain in shared resource groups.

```bash
# CLI verification
az group show --name rg-aedp-dev-002
# Should return: ResourceGroupNotFound
```

---

## Step 5 — Clean Up the State File (Optional)

If you are permanently removing an environment:

```bash
# List state files in the backend
az storage blob list \
  --account-name staedptfstateinc001 \
  --container-name tfstate \
  --query "[].name" \
  --output table

# Delete the state file
az storage blob delete \
  --account-name staedptfstateinc001 \
  --container-name tfstate \
  --name "dev.terraform.tfstate"
```

> Keep the backup in `tfstate-backups` for at least 30 days before deleting it.

---

## Recovery — If Something Goes Wrong

If the destroy was run by mistake or partially completed:

1. Locate the backed-up state file in the `tfstate-backups` container.
2. Copy it back to the `tfstate` container with the original key name.
3. Run `terraform plan` to see what Terraform thinks is missing.
4. Run `terraform apply` to restore the environment.

```bash
# Copy backup back
az storage blob copy start \
  --destination-container tfstate \
  --destination-blob "dev.terraform.tfstate" \
  --source-container tfstate-backups \
  --source-blob "<backup-file-name>" \
  --account-name staedptfstateinc001
```

---

## Safety Rules

- Never skip the dry-run step.
- Never destroy prod without change-management approval.
- Always provide a meaningful reason — it is logged against your user identity.
- The destroy pipeline logs `Build.RequestedFor` and `Build.RequestedForEmail` — there is a full audit trail.
