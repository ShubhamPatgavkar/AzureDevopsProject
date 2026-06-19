# How-To: Add a New Environment

> **Goal:** Add a brand new isolated environment (e.g. `staging`) to the aed-infra repository, complete with its own state file, pipeline variables, and CI/CD pipeline entry.

---

## Overview

Each environment in this repository is a **Terraform root module** under `environments/`. It calls the shared reusable modules and supplies environment-specific values via `terraform.tfvars` and local variables.

```mermaid
flowchart LR
    ENV["environments/staging/<br/>  main.tf<br/>  variables.tf<br/>  outputs.tf<br/>  providers.tf<br/>  backend.tf<br/>  terraform.tfvars<br/>  versions.tf"] -->|calls| MOD["modules/<br/>  networking<br/>  aks or linux-web-app<br/>  sql<br/>  monitoring<br/>  ..."]
```

---

## Step 1 — Create the Environment Folder

```bash
mkdir environments/staging
```

Copy an existing environment as a starting point:

```bash
cp environments/dev/*.tf     environments/staging/
cp environments/dev/*.tfvars environments/staging/
```

---

## Step 2 — Update `backend.tf`

Change the `key` to a unique state file name:

```hcl
# environments/staging/backend.tf
terraform {
  backend "azurerm" {
    resource_group_name  = "rg-aedp-shared-inc-001"
    storage_account_name = "staedptfstateinc001"
    container_name       = "tfstate"
    key                  = "staging.terraform.tfstate"   # ← unique per env
    use_azuread_auth     = true
  }
}
```

> Each environment **must** use a unique `key`. Sharing state between environments will corrupt both.

---

## Step 3 — Update `terraform.tfvars`

Edit the copied `.tfvars` file and change all environment-specific values:

```hcl
# environments/staging/terraform.tfvars
environment  = "staging"
project_code = "aedp"
instance     = "003"
location     = "North Europe"

vnet_name          = "vnet-webapp-staging-001"
vnet_address_space = ["10.2.0.0/16"]   # must not overlap dev (10.0.x) or prod (10.30.x)

frontend_subnet_address_prefix         = "10.2.1.0/24"
backend_subnet_address_prefix          = "10.2.2.0/24"
private_endpoint_subnet_address_prefix = "10.2.3.0/24"

app_service_plan_name = "asp-webapp-staging-001"
app_service_plan_sku  = "B2"   # cheaper for staging

tags = {
  Environment = "staging"
  Project     = "webapp"
  Owner       = "platform-team"
  ManagedBy   = "Terraform"
}
```

> **Important:** Choose a VNet address space that does **not overlap** with dev (`10.0.0.0/16`) or prod (`10.30.0.0/16`).

---

## Step 4 — Add Pipeline Variables

Create a new variable template for the environment:

```yaml
# pipelines/templates/variables/staging.yml
variables:
  - name: environment
    value: staging

  - name: workingDirectory
    value: environments/staging

  - name: terraformVersion
    value: 1.9.5

  - name: azureRegion
    value: northeurope

  - name: backendStorageAccount
    value: staedptfstateinc001
  - name: backendContainerName
    value: tfstate
  - name: backendStateKey
    value: staging.terraform.tfstate
  - name: backendResourceGroup
    value: rg-aedp-shared-inc-001
  - name: backupContainerName
    value: tfstate-backups
  - name: serviceConnection
    value: dev-az-connection
```

---

## Step 5 — Create the Pipeline Entry File

Create a new pipeline YAML at `pipelines/staging-infra-pipeline.yml`:

```yaml
trigger:
  branches:
    include:
      - staging

pool:
  vmImage: ubuntu-latest

variables:
  - group: spn-credentials
  - template: templates/variables/staging.yml

stages:
  - template: templates/stages/validate.yml
    parameters:
      workingDirectory: $(workingDirectory)
      terraformVersion: $(terraformVersion)

  - template: templates/stages/security-scan.yml
    parameters:
      workingDirectory: $(workingDirectory)
      softFail: false          # ← fail on findings in staging+
      monthlyThreshold: 0

  - template: templates/stages/plan.yml
    parameters:
      workingDirectory: $(workingDirectory)
      terraformVersion: $(terraformVersion)

  - template: templates/stages/apply.yml
    parameters:
      workingDirectory: $(workingDirectory)
      terraformVersion: $(terraformVersion)
      environment: staging
```

---

## Step 6 — Register the Pipeline in Azure DevOps

1. Open your Azure DevOps project.
2. Go to **Pipelines → New Pipeline**.
3. Select your repository.
4. Choose **Existing Azure Pipelines YAML file**.
5. Set path to `pipelines/staging-infra-pipeline.yml`.
6. Save (do not run yet).

---

## Step 7 — Create the Azure DevOps Environment

The `apply` stage references an Azure DevOps **Environment** by name. Create it:

1. Go to **Pipelines → Environments → New Environment**.
2. Name it exactly `staging` (must match the `environment` parameter in your pipeline YAML).
3. Optionally add an approval gate so applies require manual sign-off.

---

## Step 8 — Validate and Run

```bash
cd environments/staging
terraform init
terraform plan -var-file="terraform.tfvars"
```

Then push to the `staging` branch to trigger the pipeline.

---

## Checklist

- [ ] Unique folder under `environments/`
- [ ] Unique `backend.tf` key
- [ ] Non-overlapping VNet address space in `terraform.tfvars`
- [ ] Pipeline variables file at `pipelines/templates/variables/staging.yml`
- [ ] Pipeline YAML at `pipelines/staging-infra-pipeline.yml`
- [ ] Azure DevOps Environment named `staging` created
- [ ] Pipeline registered in Azure DevOps
