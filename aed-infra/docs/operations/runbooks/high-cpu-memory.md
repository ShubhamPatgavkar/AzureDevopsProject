# Runbook: High CPU / Memory

**Severity:** Warning (Severity 2 alert fires)  
**Alerts:** `alert-aks-cpu-high-prod`, `alert-aks-memory-high-prod`, `alert-sql-*-cpu-prod`  
**Environments:** Prod

---

## AKS Node High CPU

**Alert:** `alert-aks-cpu-high-prod` — triggers when average node CPU > `aks_cpu_threshold` over 15 minutes

### Step 1 — Identify the source

```bash
# See CPU usage per pod
kubectl top pods -A --sort-by=cpu

# See CPU usage per node
kubectl top nodes
```

### Step 2 — Check Container Insights (Azure Portal)

Navigate to: **AKS cluster → Insights → Nodes** — look at CPU utilisation per node, then drill down to per-pod usage.

KQL query for pod CPU:
```kql
InsightsMetrics
| where Namespace == "container.azm.ms/pod"
| where Name == "cpuUsageNanoCores"
| extend PodName = tostring(parse_json(Tags)["k8s.pod.name"])
| summarize avg(Val) / 1000000 by PodName, bin(TimeGenerated, 5m)
| order by avg_Val desc
| render timechart
```

### Step 3 — Immediate mitigations

| Cause | Action |
|---|---|
| One pod consuming all CPU | `kubectl delete pod <pod-name>` — it will restart fresh |
| All pods CPU high (legitimate load spike) | Check if HPA is scaling up pods (app team) |
| CPU-intensive Kubernetes operation (upgrade) | Wait for completion |
| Application loop / runaway process | Check pod logs: `kubectl logs <pod> --previous` |

---

## AKS Node High Memory

**Alert:** `alert-aks-memory-high-prod`

```bash
# Memory per pod
kubectl top pods -A --sort-by=memory

# Check for OOMKilled pods (memory limit hit, not node pressure)
kubectl get pods -A | grep -E "OOMKilled|Error"
```

**If the node has `MemoryPressure = True`:**

```bash
kubectl describe node <node-name>
# If memory pressure, Kubernetes will start evicting low-priority pods
# The node needs to drain or be replaced
```

**If individual pods are being OOMKilled** (different from node pressure — check `kubectl describe pod`):
- The issue is pod memory limits set too low (app team responsibility)
- Short-term: delete the pod to let it restart
- Long-term: increase `resources.limits.memory` in the Helm chart

---

## SQL High CPU

**Alert:** `alert-sql-<db>-cpu-prod` — triggers when average CPU > `sql_cpu_threshold` over 15 minutes

### Step 1 — Check query patterns

In Azure Portal → SQL database → **Query Performance Insight** — identifies the top CPU-consuming queries.

```kql
# Log Analytics — SQL CPU
AzureMetrics
| where ResourceProvider == "MICROSOFT.SQL"
| where MetricName == "cpu_percent"
| where TimeGenerated > ago(1h)
| summarize avg(Average) by bin(TimeGenerated, 5m), Resource
| render timechart
```

### Step 2 — Mitigations

| Cause | Action |
|---|---|
| Missing index causing full table scan | Add index (app team DBA) |
| Long-running transaction | Identify and kill: `SELECT * FROM sys.dm_exec_requests` |
| Too many connections | Check `connection_failed` metric — app may be leaking connections |
| Legitimate load spike | Consider scaling up from S1 to S2: change SKU in tfvars and run pipeline |

### Step 3 — Scale up SQL (if needed)

```hcl
# environments/prod/terraform.tfvars
sql_database_sku = "S2"  # or GP_Gen5_2 for General Purpose
```

Run the prod pipeline. Terraform scales the database with no downtime.

---

## Infracost Threshold Exceeded (Cost Alert)

Not a runtime performance issue, but handled the same way:

1. Download the `infracost-report` artifact from the failing pipeline run
2. Identify which resource is driving the cost increase
3. Either reduce the resource size or raise the threshold if the cost is justified
