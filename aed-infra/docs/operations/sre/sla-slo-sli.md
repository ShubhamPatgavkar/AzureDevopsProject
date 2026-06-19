# SLA, SLO, and SLI Definitions

This document defines the reliability targets for the infrastructure managed in this repository. These are infrastructure-level targets — application-level SLOs are owned by the application team.

---

## Definitions

| Term | Meaning |
|---|---|
| **SLI** (Service Level Indicator) | A specific measurable metric (e.g., request success rate) |
| **SLO** (Service Level Objective) | The target value for an SLI (e.g., 99.5% success rate) |
| **SLA** (Service Level Agreement) | A formal agreement — typically with Azure for platform components |

---

## Azure Platform SLAs (Upstream)

These are Microsoft's commitments, which form the ceiling for our SLOs:

| Service | Azure SLA |
|---|---|
| AKS (Standard tier) | 99.95% uptime for control plane |
| Azure SQL (Standard tier) | 99.99% |
| Azure App Service (P1v3) | 99.95% |
| Azure Key Vault | 99.99% |
| Azure Container Registry (Standard) | 99.9% |
| Azure Blob Storage (LRS) | 99.9% read, 99.9% write |

---

## Infrastructure SLOs

### AKS Cluster Availability

**SLI:** Percentage of 5-minute intervals where at least one node in each node pool is `Ready`

**SLO:** ≥ 99.5% over a rolling 30-day window

**Measurement:** `alert-aks-node-not-ready-prod` alert history in Azure Monitor

**Error budget:** 3.6 hours/month downtime allowed

---

### Terraform Pipeline Success Rate

**SLI:** Percentage of pipeline runs (dev + qa + prod) that complete without a pipeline failure (excluding intentional cancellations)

**SLO:** ≥ 95% over a rolling 30-day window

**Measurement:** Azure DevOps pipeline run history

**Exclusions:** Failures caused by upstream Azure API errors (transient), quota exhaustion

---

### SQL Private Endpoint Connectivity

**SLI:** Percentage of 5-minute intervals where `connection_failed` metric is < 10 for the production database

**SLO:** ≥ 99.9% over a rolling 30-day window

**Measurement:** `alert-sql-*-failed-conn-prod` alert history

---

### Key Vault Secret Access Availability

**SLI:** Azure Key Vault availability metric

**SLO:** ≥ 99.95% (matches Azure SLA)

**Measurement:** `alert-kv-availability-prod` alert history

---

## Error Budget Policy

| Remaining Error Budget | Action |
|---|---|
| > 50% | Normal operations, new features welcome |
| 25–50% | Review recent incidents, prioritise reliability |
| < 25% | Freeze non-essential changes, focus on reliability work |
| 0% (exhausted) | Stop all feature work, incident review mandatory |

---

## Reporting

SLO performance is reviewed monthly. Pull the data from:

```kql
// AKS node not-ready incidents last 30 days
AlertsManagementResources
| where type =~ "microsoft.alertsmanagement/alerts"
| where properties.alertRule contains "node-not-ready"
| where properties.startDateTime > ago(30d)
| project StartTime=properties.startDateTime, EndTime=properties.resolvedDateTime, Duration=properties.duration
```

There is no automated SLO dashboard currently — this is a manual review process using Azure Monitor alert history.
