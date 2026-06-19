# Logging and Observability

All logs are centralised in **Log Analytics** workspaces deployed by `modules/monitoring/`. Application Insights provides application-level telemetry.

---

## Log Analytics Workspaces

| Environment | Workspace Name | Retention |
|---|---|---|
| Dev | `log-aedp-dev-northeurope` (or similar) | 30 days |
| QA | `log-aedp-qa-northeurope` | 30 days |
| Prod | `log-myapp-prod-centralindia` | 90 days |

Retention is set in `modules/monitoring/log-analytics.tf` via the `log_retention_days` variable.

---

## Diagnostic Settings

Defined in `modules/monitoring/diagnostic-settings.tf`. Every major resource ships logs to Log Analytics:

| Resource | Log Categories |
|---|---|
| AKS | `kube-apiserver`, `kube-audit`, `kube-controller-manager`, `kube-scheduler`, `guard` |
| SQL Server | `SQLInsights`, `AutomaticTuning`, `QueryStoreRuntimeStatistics`, `Errors` |
| Key Vault | `AuditEvent`, `AzurePolicyEvaluationDetails` |
| App Service | `AppServiceHTTPLogs`, `AppServiceConsoleLogs`, `AppServiceAppLogs` |
| ACR | `ContainerRegistryRepositoryEvents`, `ContainerRegistryLoginEvents` |

---

## Application Insights

Defined in `modules/monitoring/app-insights.tf`. One App Insights instance per environment.

| Setting | Dev / QA | Prod |
|---|---|---|
| Sampling rate | 50% | 100% |
| Retention | 90 days | 90 days |
| Connection type | Key-based | Key-based |

The instrumentation key / connection string is stored in Key Vault and injected into the application as an environment variable (`APPLICATIONINSIGHTS_CONNECTION_STRING`).

---

## Container Insights (AKS only — Prod)

Container Insights is enabled in the AKS module via OMS Agent:

```hcl
oms_agent {
  log_analytics_workspace_id = var.log_analytics_workspace_id
}
```

This provides:
- Per-pod CPU and memory metrics
- Container log forwarding
- Node health metrics
- Live data view in Azure Portal

Prod only — not enabled in dev/qa to reduce cost.

---

## Useful KQL Queries

### AKS — Recent Errors from All Containers

```kql
ContainerLog
| where TimeGenerated > ago(1h)
| where LogEntry contains "ERROR" or LogEntry contains "error" or LogEntry contains "Exception"
| project TimeGenerated, ContainerName, LogEntry
| order by TimeGenerated desc
```

### AKS — Pod CPU Over 80% in Last Hour

```kql
InsightsMetrics
| where Namespace == "container.azm.ms/pod"
| where Name == "cpuUsageNanoCores"
| extend PodName = tostring(parse_json(Tags)["k8s.pod.name"])
| summarize avg(Val) / 1000000 by PodName, bin(TimeGenerated, 5m)
| where avg_Val > 0.8
| render timechart
```

### SQL — Failed Connection Attempts

```kql
AzureMetrics
| where ResourceProvider == "MICROSOFT.SQL"
| where MetricName == "connection_failed"
| where TimeGenerated > ago(1h)
| summarize sum(Total) by bin(TimeGenerated, 5m), Resource
| render timechart
```

### App Service — HTTP 5xx Errors

```kql
AppServiceHTTPLogs
| where TimeGenerated > ago(1h)
| where ScStatus >= 500
| project TimeGenerated, CsHost, CsUriStem, ScStatus, TimeTaken
| order by TimeGenerated desc
```

### Key Vault — Secret Access Audit

```kql
AzureDiagnostics
| where ResourceProvider == "MICROSOFT.KEYVAULT"
| where OperationName contains "SecretGet"
| project TimeGenerated, identity_claim_upn_s, requestUri_s, resultType
| order by TimeGenerated desc
```

### Pipeline Failure Count by Stage (Last 7 Days)

```kql
// Not from Log Analytics — use ADO Analytics (Boards → Analytics)
// Or check pipeline run history in Azure DevOps
```

---

## Security Monitoring (Prod)

The `security` solution is deployed in the prod Log Analytics workspace. This enables:

- Microsoft Defender for Cloud recommendations forwarding to Log Analytics
- Azure Security Center alerts
- Threat detection for SQL, Key Vault, and storage

```bash
# Check Defender for Cloud recommendations
az security assessment list \
  --subscription <subscription-id> \
  --query "[?status.code=='Unhealthy'].{Name:displayName, Severity:metadata.severity}" \
  --output table
```

---

## Log Export / Long-Term Retention

Logs older than the workspace retention period are automatically deleted. For compliance use cases requiring longer retention:

1. Configure Azure Monitor export to the `staedptfstateinc001` storage account
2. Or use Azure Monitor workspace data export rules to archive to a cold storage account

This is not currently configured — raise a ticket if audit log retention beyond 90 days is required.
