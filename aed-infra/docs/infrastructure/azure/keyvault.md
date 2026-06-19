# Key Vault

## Overview

Azure Key Vault is used to store secrets that must not appear in Terraform state, environment variables, or pipeline logs. It is a **shared resource** that exists in `rg-aedp-shared-inc-001` and is referenced by all environments as a data source.

| Property | Value |
|---|---|
| Vault name | `aed-prod-key-vault` |
| Resource group | `rg-aedp-shared-inc-001` |
| Region | Shared (pre-existing) |
| Managed by | Pre-existing — referenced via data source |

---

## Secrets Stored

| Secret name | Content | Written by | Read by |
|---|---|---|---|
| `sql-admin-password` | Auto-generated SQL admin password | Terraform (`random_password`) | Application at runtime |
| `sql-connection-string` | Full ODBC connection string | Terraform (constructed) | Application backend |

> Additional application-level secrets (API keys, third-party credentials) are stored here by the application pipeline, not the infra pipeline.

---

## How the Password is Generated

```hcl
# modules/sql/main.tf
resource "random_password" "sql_admin" {
  length           = 24
  special          = true
  override_special = "!#$%&*()-_=+[]{}<>:?"
}

resource "azurerm_key_vault_secret" "sql_password" {
  name         = "sql-admin-password"
  value        = random_password.sql_admin.result
  key_vault_id = var.key_vault_id
}
```

The password is generated on the first `terraform apply` and stored in Key Vault. Subsequent applies do not regenerate it (Terraform tracks the `random_password` resource in state).

---

## Access Model

### Dev/QA — App Service

App Service apps read secrets from Key Vault using the App Service **System-Assigned Managed Identity**. The identity is granted `Key Vault Secrets User` on the vault.

Apps reference secrets using Key Vault references in App Settings:

```
@Microsoft.KeyVault(VaultName=aed-prod-key-vault;SecretName=sql-admin-password)
```

### Prod — AKS Workload Identity

In prod, the backend pod reads Key Vault secrets using **OIDC Workload Identity** — no credentials in the pod. The full chain is:

```
Backend Pod → annotated Kubernetes Service Account
           → Federated Identity Credential (OIDC token exchange)
           → User-Assigned Managed Identity
           → Key Vault Secrets User role on the vault
           → Secret value returned
```

See [managed-identity.md](managed-identity.md) for the Terraform resources that build this chain.

---

## Referencing Key Vault in Terraform

```hcl
# environments/prod/data.tf
data "azurerm_key_vault" "shared" {
  name                = var.existing_keyvault_name           # "aed-prod-key-vault"
  resource_group_name = var.existing_keyvault_resource_group # "rg-aedp-shared-inc-001"
}

# Pass to modules that need to write or read secrets
module "sql" {
  ...
  key_vault_id = data.azurerm_key_vault.shared.id
}
```

---

## Key Vault Access Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| `(Forbidden) Caller is not authorized` from pod | Managed identity lacks role or federated credential is wrong | Check role assignment and OIDC subject claim |
| `(Forbidden)` from Terraform apply | SPN lacks Key Vault permission | Add `Key Vault Administrator` role to SPN |
| `SecretNotFound` | Wrong secret name | `az keyvault secret list --vault-name aed-prod-key-vault` |
| Vault in soft-delete state blocks recreation | Same vault name after purge | `az keyvault recover --name aed-prod-key-vault` |
