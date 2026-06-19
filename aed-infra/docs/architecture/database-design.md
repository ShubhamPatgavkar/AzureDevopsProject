# Database Design

This document covers the infrastructure design of the Azure SQL layer — server configuration, database setup, access model, and security controls. Application-level schema design lives in the application repositories.

---

## Azure SQL Infrastructure

All environments use Azure SQL Server v12.0 with a single database per environment.

| Property | Dev/QA | Prod |
|---|---|---|
| Server name | `sql-webapp-dev-001` / `sql-webapp-qa-001` | `my-prod-sql-server` |
| Database name | `sqldb-webapp-dev` | `prod_db` |
| Admin username | `sqladmin` | `sqladminprod2` |
| Admin password | Auto-generated, stored in Key Vault | Auto-generated, stored in Key Vault |
| SKU | S1 (20 DTUs) | S1 (20 DTUs, 5GB max) |
| TLS version | 1.2 minimum | 1.2 minimum |
| Public network access | Disabled | Disabled |
| Audit log retention | 7 days | 90 days |

---

## Access Model

```mermaid
graph TB
    subgraph Infra["Infrastructure — Terraform managed"]
        KV["Key Vault<br/>aed-prod-key-vault"]
        SQL["Azure SQL Server<br/>No public endpoint"]
        PE["Private Endpoint<br/>snet-private-endpoint"]
        DNS["Private DNS Zone<br/>privatelink.database.windows.net"]
    end

    subgraph Apps["Applications"]
        BE_DEV["Backend App Service<br/>(dev/qa) — VNet integrated"]
        BE_PROD["Backend Pod<br/>(prod) — AKS node"]
    end

    TF["Terraform apply"] -->|generates password| KV
    TF -->|provisions| SQL
    SQL --> PE --> DNS
    BE_DEV -->|reads DB_PASSWORD from KV| KV
    BE_DEV -->|connects via private endpoint| PE
    BE_PROD -->|reads secret via Workload Identity| KV
    BE_PROD -->|connects via private endpoint| PE
```

### Password Management

SQL admin passwords are **never hard-coded**. Terraform uses the `random_password` resource to generate a strong password at provisioning time and writes it to Key Vault as a secret. The application reads the password from Key Vault at startup — it is never stored in environment variables, config files, or pipeline variables.

```
Terraform → random_password → azurerm_key_vault_secret (name: "sql-admin-password")
Application → reads secret from Key Vault via Workload Identity → connects to SQL
```

### Application Connection

Applications connect to SQL using:
- **ODBC Driver 18 for SQL Server** (as configured in the backend App Service settings)
- `DB_TRUST_CERT = "no"` — TLS certificate validation is enforced
- Connection string pulled from Key Vault at runtime

---

## Private Endpoint Configuration

SQL servers in all environments have public access disabled. Access is exclusively via private endpoint:

| Resource | Value |
|---|---|
| Private endpoint name | `pe-<sql-server-name>` |
| Subnet | `snet-private-endpoint` |
| Private DNS zone | `privatelink.database.windows.net` |
| DNS A-record | `<server-name>.database.windows.net` → private IP |

The private DNS zone is linked to the environment's VNet so that any resource inside the VNet resolves the SQL FQDN to the private IP automatically.

---

## SQL Server Security Configuration

| Setting | Value | Why |
|---|---|---|
| `minimum_tls_version` | `1.2` | Disable TLS 1.0/1.1 (deprecated, weak) |
| `public_network_access_enabled` | `false` | Enforce private-only access |
| `azuread_authentication_only` | `false` | SQL auth needed for application; Entra-only would require AAD identity in connection string |
| Audit logs | Enabled | Stored in Log Analytics Workspace |
| Threat detection | Enabled via Defender for Cloud | Anomalous query patterns, brute force detection |

---

## Managed by Terraform

The following Terraform files manage the SQL infrastructure:

| File | Purpose |
|---|---|
| `modules/sql/sql-server.tf` | SQL Server resource, admin credentials, auditing |
| `modules/sql/database.tf` | Database SKU, collation, max size |
| `modules/sql/main.tf` | Module orchestration |
| `modules/sql/outputs.tf` | FQDN, database name (consumed by store-outputs pipeline stage) |
| `modules/private-endpoint/main.tf` | Private endpoint for SQL |
| `modules/private-dns/main.tf` | DNS zone + VNet link |

---

## Database Connection Troubleshooting

See [../operations/runbooks/sql-unreachable.md](../operations/runbooks/sql-unreachable.md) for step-by-step diagnosis of connectivity failures.

| Symptom | Most likely cause |
|---|---|
| `server not found or not accessible` | Private DNS zone not linked to VNet |
| `Login failed for user` | App using wrong credentials / KV secret name mismatch |
| `Cannot open database` | Wrong database name in connection string |
| `Connection refused` | Public access is disabled (expected) — check app is inside VNet |
