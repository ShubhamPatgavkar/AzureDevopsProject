# Artifact Management

## Pipeline Artifacts

Every pipeline run produces artifacts that are stored and downloadable from the Azure DevOps pipeline run summary. These artifacts serve as the audit trail for every infrastructure change.

---

## Artifact Catalogue

| Artifact name | Produced by | Stage | Content |
|---|---|---|---|
| `checkov-report` | Checkov step | SecurityScan | JUnit XML of all Checkov scan findings |
| `tfsec-report` | tfsec step | SecurityScan | JUnit XML of all tfsec findings |
| `infracost-report` | Infracost step | SecurityScan | HTML cost breakdown (INR) |
| `terraform-plan` | Plan step | Plan | Binary Terraform plan file |

---

## Terraform Plan Artifact

The plan artifact is the most critical — it ensures the **Apply stage uses exactly the plan that was reviewed and approved**, not a fresh plan that might differ.

```
Plan stage:
  terraform plan -out=tfplan
  → Published as artifact "terraform-plan"

Apply stage:
  → Downloads artifact "terraform-plan"
  terraform apply tfplan
```

This prevents the TOCTOU (Time of Check, Time of Use) problem where a plan shows one change but apply does something different because the environment changed between the two steps.

---

## Security Scan Artifacts

### Checkov Report

Format: JUnit XML (`results_junitxml.xml`)

- Published to the **Tests tab** in the ADO pipeline run UI — passed checks show green, failed checks show red
- Also available as a downloadable artifact `checkov-report`
- Includes check ID, resource address, file path, and line number for each finding

### Tfsec Report

Format: JUnit XML (`tfsec-results.xml`)

- Same publishing mechanism as Checkov — appears in Tests tab
- Artifact: `tfsec-report`

---

## Infracost Report

Format: HTML (`infracost-report.html`) + JSON (`infracost-report.json`)

- The HTML report shows a table of all resources with their estimated monthly cost in INR
- The JSON report is machine-readable — used by the cost threshold check (if enabled)
- Download from the `infracost-report` artifact in any pipeline run

---

## Artifact Retention

Azure DevOps retains pipeline artifacts for the **project's default retention period** (typically 30 days for YAML pipelines). After that, artifacts are automatically deleted.

To retain a specific run's artifacts indefinitely:
1. Go to the pipeline run in ADO
2. **⋮ → Retain run** — this marks the run as retained and prevents artifact deletion

It is recommended to retain the artifacts for every prod apply run for compliance and audit purposes.

---

## State Backup Artifacts

The destroy pipeline writes state backups to Azure Blob Storage (not ADO artifacts):

```
Storage account: staedptfstateinc001
Container:       tfstate-backups
Files:
  dev.terraform.tfstate.backup.<ISO-timestamp>
  qa.terraform.tfstate.backup.<ISO-timestamp>
  prod.terraform.tfstate.backup.<ISO-timestamp>
```

These are permanent (not subject to ADO retention) and serve as the recovery point for accidental destruction. See [../operations/runbooks/state-lock.md](../operations/runbooks/state-lock.md) for recovery procedures.
