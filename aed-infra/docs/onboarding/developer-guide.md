# Developer Guide

Day-to-day guide for working in this repository as an infrastructure engineer.

---

## Repository Layout

```
aed-infra/
├── environments/       ← Root Terraform modules (one per environment)
│   ├── dev/
│   ├── qa/
│   └── prod/
├── modules/            ← Reusable Terraform modules
├── pipelines/          ← Azure DevOps YAML pipelines and templates
└── docs/               ← This documentation
```

Changes typically go in one of:
- **`modules/`** — when adding or changing infrastructure behaviour (new resource, new variable)
- **`environments/<env>/`** — when changing values for a specific environment (tfvars, wiring modules together)
- **`pipelines/`** — when changing CI/CD behaviour

---

## Making Infrastructure Changes

### For a module change (affects all environments using it)

1. Edit the module in `modules/<module-name>/`
2. Update `variables.tf` or `outputs.tf` if you added inputs/outputs
3. Update the environment root module(s) to pass the new variable
4. Test locally: `cd environments/dev && terraform plan`
5. Commit to a feature branch and raise a PR

### For an environment-specific change (e.g., increasing SQL SKU in prod)

1. Edit `environments/prod/terraform.tfvars`
2. Run `terraform plan` locally to verify the change
3. Commit and raise a PR targeting the `main` branch
4. After merge, trigger the prod pipeline manually in ADO

---

## Branch Strategy

| Branch | Environment | Who Triggers Pipeline |
|---|---|---|
| `dev` | Dev | Auto-trigger on push |
| `qa` | QA | Auto-trigger on push |
| `main` | Prod | Manual trigger (or PR merge) |

Work on feature branches. Raise PRs to `dev` first, then promote to `qa` and `main`.

See [../cicd/branching-strategy.md](../cicd/branching-strategy.md) for the full strategy.

---

## Code Conventions

### Terraform

- Variables must have a `description` field — always
- Outputs that contain secrets must have `sensitive = true`
- All resources must have the tags block passed from the parent module
- Name resources using the project naming convention: `<type>-<project>-<env>-<location>-<instance>`
- Do not use `count` for conditional resources — use `for_each` or a boolean variable with a conditional block

```hcl
# Good
resource "azurerm_sql_server" "main" {
  name                = var.sql_server_name
  location            = var.location
  resource_group_name = var.resource_group_name
  tags                = var.tags
  ...
}

# Avoid
resource "azurerm_sql_server" "sql1" {  # Bad name
  ...
  # Missing tags
}
```

### Pipelines

- All pipeline stages go in `pipelines/templates/stages/`
- All pipeline steps go in `pipelines/templates/steps/`
- Environment-specific variable values go in `pipelines/templates/variables/<env>.yml`
- Do not duplicate step logic — create a template step and call it from multiple places

---

## Running Pipelines Manually

In Azure DevOps → Pipelines → select the pipeline → **Run pipeline**:

- Choose the correct branch
- All parameters have defaults — only override if needed

---

## Reviewing Security Scan Results

Every pipeline run produces Checkov and tfsec reports:

1. Open the pipeline run in ADO
2. Click **Artifacts** → download `checkov-report` or `tfsec-report`
3. Review findings — HIGH severity items should have a clear reason to suppress or a fix

See [../security/vulnerability-scanning.md](../security/vulnerability-scanning.md) for how to suppress findings.

---

## Pull Request Checklist

Before raising a PR:

- [ ] `terraform fmt -recursive` — code is formatted
- [ ] `terraform validate` — no syntax errors
- [ ] `terraform plan` — plan output reviewed, no unexpected changes
- [ ] Variables have descriptions
- [ ] New modules have `README` or are documented in `docs/infrastructure/terraform/module-usage.md`
- [ ] No secrets in code (passwords, connection strings, client secrets)
- [ ] If changing pipeline templates, tested in dev pipeline first

---

## Useful Commands

```bash
# Format all Terraform code
terraform fmt -recursive

# Validate syntax
terraform validate

# Check for drift in dev
cd environments/dev
terraform plan

# List all resources in Terraform state
terraform state list

# View a specific resource in state
terraform state show module.networking.azurerm_virtual_network.main

# Import an existing resource into state (rare)
terraform import module.sql.azurerm_sql_server.main /subscriptions/.../resourceGroups/.../providers/Microsoft.Sql/servers/...
```
