# Secrets Management

All secrets in this project are stored in **Azure Key Vault** (`aed-prod-key-vault` in `rg-aedp-shared-inc-001`). No secrets are stored in code, environment variables files, or pipeline variables in plaintext.

---

## Secrets Stored in Key Vault

| Secret Name | Description | Created By | Consumed By |
|---|---|---|---|
| `sql-admin-password` | SQL Server admin password (auto-generated) | Terraform (`random_password` + KV secret resource) | Application via Workload Identity / Managed Identity |
| `sql-connection-string` | Full connection string | Terraform | Application |
| `applicationinsights-connection-string` | App Insights telemetry key | Terraform | Application |

---

## SQL Password Lifecycle

The SQL admin password is never manually set. Terraform generates and manages it:

```hcl
# modules/sql/main.tf
resource "random_password" "sql_admin" {
  length           = 16
  special          = true
  override_special = "!#$%&*()-_=+[]{}<>:?"
}

resource "azurerm_key_vault_secret" "sql_password" {
  name         = "sql-admin-password"
  value        = random_password.sql_admin.result
  key_vault_id = var.key_vault_id
}
```

The plaintext password:
- Is never written to pipeline logs
- Is never stored in Terraform state unencrypted (state is encrypted at rest in Azure Blob with TLS 1.2 in transit)
- Rotates when `terraform apply` is run with `-replace=random_password.sql_admin`

**To rotate the SQL password:**
```bash
cd environments/prod
terraform apply -replace='module.sql.random_password.sql_admin'
```

This generates a new password, updates Key Vault, and updates the SQL server — no downtime.

---

## Access Model

### Dev / QA — App Service Managed Identity

App Service accesses Key Vault using its system-assigned managed identity:

```
App Service (Managed Identity)
    → Key Vault RBAC: Key Vault Secrets User role
    → Read secret: sql-admin-password
```

No credentials are needed — Azure handles the identity token exchange.

### Prod — AKS Workload Identity (OIDC)

AKS pods access Key Vault using Workload Identity:

```
AKS Pod (backend namespace)
    → Kubernetes SA (backend-sa, annotated with MI client ID)
    → OIDC federated credential
    → User-assigned managed identity
    → Key Vault RBAC: Key Vault Secrets User role
    → Read secret: sql-admin-password
```

See [../infrastructure/azure/managed-identity.md](../infrastructure/azure/managed-identity.md) for the full chain.

---

## ADO Pipeline Secrets

Pipeline authentication uses **Workload Identity Federation (WIF)** — no client secret is stored:

- Service connection: `dev-az-connection` (ADO managed OIDC)
- Client ID: `e740e1b4-1c7d-4aa3-90c7-98755ed39741` (CloudForgeX-azure-enterprise-devops-platform)

The Infracost API key is stored in the `spn-credentials` variable group in Azure DevOps. This is the only secret in ADO variable groups — it is marked as secret (masked in logs).

---

## What NOT to Do

- Do not hardcode secrets in `terraform.tfvars` files
- Do not log secrets using `output { sensitive = false }` — all secret outputs must be `sensitive = true`
- Do not store secrets in pipeline YAML files or `variables/` templates
- Do not put credentials in Git — pre-commit hooks or secret scanning should catch this
