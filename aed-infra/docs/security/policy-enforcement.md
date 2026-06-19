# Policy Enforcement

---

## Current State

Policy enforcement in this project is applied at two levels:

1. **Pipeline-level** — Checkov and tfsec scan every Terraform change before it is applied
2. **Azure-level** — Microsoft Defender for Cloud applies built-in policy initiatives

**Azure Policy via Terraform (`modules/security/policies.tf`) is currently a placeholder** — custom policy assignments are planned but not yet deployed.

---

## Pipeline Enforcement (Checkov + tfsec)

This is the primary enforcement mechanism. Every pipeline run executes:

- **Checkov**: Checks ~450+ Azure rules against CIS, NIST, SOC2 benchmarks
- **tfsec**: Checks Terraform-specific security patterns

Both run with `--soft-fail` (advisory mode). See [vulnerability-scanning.md](vulnerability-scanning.md) for details.

**To make a specific check mandatory** (block the pipeline):

Edit `pipelines/templates/steps/checkov.yml` and remove `--soft-fail`:
```yaml
# Remove this flag to make Checkov fail the pipeline on findings
--soft-fail true
```

This is not currently done because some findings are accepted risks that would cause false positives on every run.

---

## Microsoft Defender for Cloud (Built-in Policies)

Defender for Cloud applies several built-in Azure Policy initiatives automatically:

| Initiative | Coverage |
|---|---|
| Azure Security Benchmark | 200+ controls across compute, storage, networking |
| Microsoft Cloud Security Benchmark | Updated version of ASB |
| Defender for Servers | VM vulnerability assessment |
| Defender for SQL | SQL threat detection, vulnerability assessment |

These create **security recommendations** in the Defender for Cloud portal. They do not block resource creation (effect is `Audit` or `AuditIfNotExists`).

```bash
# View active recommendations
az security assessment list \
  --query "[?status.code=='Unhealthy'].{Name:displayName, Severity:metadata.severity}" \
  --output table
```

---

## NSG-Level Policy

All subnets require an NSG — this is enforced implicitly by the Terraform module structure. The `networking` module creates subnets and the `network-security-group` module creates NSGs. The environment root modules wire them together.

There is no Azure Policy enforcing this at the Azure API level yet — it relies on infrastructure-as-code discipline.

---

## Planned Custom Azure Policies

To be implemented in `modules/security/policies.tf`:

```hcl
# Example structure — not yet deployed
resource "azurerm_policy_assignment" "require_tls_sql" {
  name                 = "require-tls-12-sql"
  scope                = "/subscriptions/${var.subscription_id}"
  policy_definition_id = "/providers/Microsoft.Authorization/policyDefinitions/..."
  display_name         = "Require TLS 1.2 on SQL Servers"
  enforce              = true  # Deny effect
}
```

Planned policies:
1. **Deny public SQL access** — Prevent SQL servers from having `public_network_access_enabled = true`
2. **Require private endpoint for Key Vault** — Deny KV without private endpoint in the prod subscription
3. **Require tags** — Audit resources missing `environment` and `project` tags
4. **Allowed locations** — Restrict resource creation to `northeurope` and `centralindia`

---

## Terraform Sentinel / Open Policy Agent

Not currently in use. If policy-as-code beyond Checkov/tfsec is needed, the options are:

- **Terraform Sentinel** (requires Terraform Cloud/Enterprise — not applicable here)
- **OPA + Conftest** — can scan Terraform plan JSON against custom Rego rules, runnable in the pipeline before apply

Raise a discussion item if this level of enforcement is needed.
