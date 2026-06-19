# Monitoring Alerts

All alerts are managed by Terraform in `modules/monitoring/`. Alerts are deployed per environment — only prod has the full alert set.

---

## Alert Architecture

```
Azure Monitor
│
├── Metric Alerts (near-real-time, 1-min granularity)
│   ├── AKS alerts
│   ├── SQL alerts
│   ├── App Service alerts
│   ├── ACR alerts
│   └── Key Vault alerts
│
└── Action Groups
    ├── ag-critical-<env>   (Severity 0–1)
    └── ag-warning-<env>    (Severity 2)
```

---

## AKS Alerts

Defined in `modules/monitoring/alerts-aks.tf`

| Alert Name | Metric | Threshold | Window | Severity | Action Group |
|---|---|---|---|---|---|
| `alert-aks-cpu-high-<env>` | CPU % | `aks_cpu_threshold` | PT5M eval / PT15M window | 2 | ag-warning |
| `alert-aks-memory-high-<env>` | Memory % | `aks_memory_threshold` | PT5M eval / PT15M window | 2 | ag-warning |
| `alert-aks-node-not-ready-<env>` | Nodes not ready | > 0 | PT5M eval / PT5M window | 0 | ag-critical |

**Threshold values set in prod tfvars:**
```hcl
aks_cpu_threshold    = 80
aks_memory_threshold = 80
```

Runbook: [node-not-ready.md](../runbooks/node-not-ready.md) | [high-cpu-memory.md](../runbooks/high-cpu-memory.md)

---

## SQL Alerts

Defined in `modules/monitoring/alerts-sql.tf`

| Alert Name | Metric | Threshold | Window | Severity |
|---|---|---|---|---|
| `alert-sql-<db>-cpu-<env>` | `cpu_percent` | `sql_cpu_threshold` | PT5M / PT15M | 2 |
| `alert-sql-<db>-storage-<env>` | `storage_percent` | `sql_storage_threshold` | PT15M / PT1H | 1 |
| `alert-sql-<db>-failed-conn-<env>` | `connection_failed` | > 10 | PT5M / PT5M | 2 |

**Note:** Storage is severity 1 because SQL Standard tier has a fixed max storage; running out causes write failures with no self-healing.

**Threshold values:**
```hcl
sql_cpu_threshold     = 80
sql_storage_threshold = 85
```

Runbook: [sql-unreachable.md](../runbooks/sql-unreachable.md)

---

## App Service Alerts

Defined in `modules/monitoring/alerts-webapp.tf`

| Alert Name | Metric | Threshold | Window | Severity |
|---|---|---|---|---|
| `alert-webapp-5xx-<env>` | `Http5xx` | > 10 | PT5M / PT5M | 1 |
| `alert-webapp-response-time-<env>` | `HttpResponseTime` | > response threshold | PT5M / PT15M | 2 |
| `alert-webapp-queue-<env>` | `RequestsInApplicationQueue` | > 100 | PT5M / PT5M | 2 |

---

## Key Vault Alerts

Defined in `modules/monitoring/alerts-keyvault.tf`

| Alert Name | Metric | Threshold | Severity |
|---|---|---|---|
| `alert-kv-availability-<env>` | `Availability` | < 100% | 1 |

---

## ACR Alerts

Defined in `modules/monitoring/alerts-acr.tf`

| Alert Name | Metric | Threshold | Severity |
|---|---|---|---|
| `alert-acr-failed-push-<env>` | `TotalPullCount` / run failures | custom | 2 |

---

## Action Groups

Defined in `modules/monitoring/action-groups.tf`

| Action Group | Severity | Notification |
|---|---|---|
| `ag-critical-<env>` | 0–1 | Email + configured receivers |
| `ag-warning-<env>` | 2 | Email only |

To add notification channels (PagerDuty, Slack webhook, etc.) update `modules/monitoring/action-groups.tf` and add the relevant `webhook_receiver` or `azure_app_push_receiver` block.

---

## Alert Suppression

To temporarily suppress an alert (e.g. during a planned maintenance window):

1. Azure Portal → Monitor → Alerts → Action Rules
2. Create a suppression rule scoped to the affected resource
3. Set a time window and suppress action groups
4. Remove the suppression rule after maintenance

Do not disable alerts in Terraform unless they are genuinely no longer needed — disabling a firing alert hides real problems.

---

## Viewing Fired Alerts

```bash
# Azure CLI — list fired alerts
az monitor metrics alert list \
  --resource-group rg-prod-infra \
  --query "[].{Name:name, State:enabled, Severity:severity}" \
  --output table

# Portal: Monitor → Alerts → Alert history
```
