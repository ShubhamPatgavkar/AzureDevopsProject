# Pipeline Overview

## Pipeline Catalogue

Five Azure DevOps pipelines manage this repository:

| Pipeline | File | Trigger | Purpose |
|---|---|---|---|
| Dev Infra Deploy | `pipelines/dev-infra-pipeline.yml` | Push to `dev` branch | Provision/update dev environment |
| QA Infra Deploy | `pipelines/qa-pipeline.yml` | Push to `dev/qa` branch | Provision/update QA environment |
| Prod Infra Deploy | `pipelines/prod-infra-pipeline.yml` | Push to `feature/prod/infra` | Provision/update prod environment |
| Root Prod Pipeline | `Prod-Pipeline.yml` | Push to `feature/prod/infra` | Alternative prod pipeline (root level) |
| Destroy Infrastructure | `pipelines/destroy-infra-pipeline.yml` | Manual trigger only | Safely destroy any environment |

---

## Standard Pipeline Flow

Every deploy pipeline (dev/qa/prod) follows the same stage sequence:

```mermaid
graph LR
    V["1. FormatValidate<br/>terraform fmt + validate"] --> S
    S["2. SecurityScan<br/>Checkov + tfsec + Infracost<br/>(parallel jobs)"] --> P
    P["3. Plan<br/>terraform plan<br/>Publish artifact"] --> A
    A["4. Apply<br/>terraform apply<br/>ADO Environment gate"]
    PROD_ONLY["5. StoreOutputs<br/>Extract outputs → prod-aks-config VG<br/>(prod only)"] 
    A -->|prod only| PROD_ONLY
```

---

## Stage Descriptions

### 1. FormatValidate

- Runs `terraform fmt -check -recursive` — fails if any file is not properly formatted
- Runs `terraform validate` — fails if the configuration has syntax or type errors
- Fast gate: catches basic issues before wasting time on plan/apply

### 2. SecurityScan

Three jobs run **in parallel**:

| Job | Tool | Version | What it checks |
|---|---|---|---|
| Checkov | Docker `bridgecrew/checkov` | `3.2.255` | IaC misconfigurations against CIS/NIST/SOC2 |
| Tfsec | Binary download | `v1.28.6` | Terraform-specific security patterns |
| Infracost | Script install | `0.10.35` | Cost estimation in INR |

Results are published to the pipeline **Tests tab** and stored as downloadable artifacts. All environments currently use `softFail: true` — findings are advisory.

### 3. Plan

- Runs `terraform init` with backend config
- Runs `terraform plan -out=tfplan`
- Publishes the plan file as a pipeline artifact (consumed by Apply stage)

### 4. Apply

- Downloads the plan artifact from the Plan stage
- Runs `terraform apply tfplan`
- References an **Azure DevOps Environment** — prod requires manual approval before apply runs

### 5. StoreOutputs (prod only)

- Runs `terraform output` to extract values
- Writes them to the `prod-aks-config` variable group via the ADO REST API
- Downstream app pipelines consume these values for Helm deployments

---

## Template Architecture

All stages are **templates** — no logic is duplicated across pipeline files:

```
pipelines/templates/
├── stages/
│   ├── validate.yml         # FormatValidate stage
│   ├── security-scan.yml    # SecurityScan stage (orchestrates 3 jobs)
│   ├── plan.yml             # Plan stage
│   ├── apply.yml            # Apply stage
│   └── store-outputs.yml    # StoreOutputs stage
└── steps/
    ├── fmt.yml              # terraform fmt
    ├── validate.yml         # terraform validate
    ├── checkov.yml          # Checkov scan
    ├── tfsec.yml            # tfsec scan
    ├── infracost.yml        # Infracost cost estimation
    ├── terraform-init.yml   # terraform init
    ├── terraform-plan.yml   # terraform plan
    ├── terraform-apply.yml  # terraform apply
    ├── backup-state.yml     # state backup (destroy pipeline)
    └── terraform-destroy.yml # terraform destroy (destroy pipeline)
```

---

## Destroy Pipeline

The destroy pipeline has additional safety gates beyond the normal flow:

```
Validation Stage
  ├── confirmEnvironment must match actual environment name
  ├── confirmDestroy must equal the string "DESTROY"
  └── reason must be provided (audit trail)
       ↓
BackupState Stage
  └── Copies state to tfstate-backups container
       ↓
PlanDestroy Stage
  └── terraform plan -destroy (published as artifact)
       ↓
  ┌── dryRun=true → DryRunSummary (no deletion)
  └── dryRun=false → ADO Environment approval → ExecuteDestroy
```

See [rollback-process.md](rollback-process.md) and the [Incident Runbook](../operations/sre/incident-management.md) for destroy recovery.

---

## Variable Inheritance

Each pipeline combines two variable sources:

```yaml
variables:
  - group: spn-credentials        # Azure service principal secrets
  - template: templates/variables/dev.yml  # Environment-specific config
```

See [azure-devops-pipelines.md](azure-devops-pipelines.md) for all variables and their values.
