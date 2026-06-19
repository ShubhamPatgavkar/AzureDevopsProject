# Incident Management

---

## Severity Levels

| Severity | Label | Description | Response Time | Example |
|---|---|---|---|---|
| SEV-0 | Critical | Production down or major data risk | Immediate (< 15 min) | AKS all nodes NotReady, SQL unreachable |
| SEV-1 | High | Production degraded, significant user impact | < 1 hour | 5xx error spike, Key Vault unavailable |
| SEV-2 | Warning | Performance degradation, no data loss | < 4 hours | High CPU on SQL, slow response times |
| SEV-3 | Low | Informational, no immediate user impact | Next business day | Checkov advisory finding, cost threshold |

Severity is derived from Azure Monitor alert severity settings (Severity 0 = SEV-0, etc.).

---

## Incident Response Process

### 1. Detect

Incidents are detected via Azure Monitor alerts → action groups → email notification.

For SEV-0 and SEV-1, the `ag-critical-prod` action group fires.  
For SEV-2, the `ag-warning-prod` action group fires.

### 2. Acknowledge

- Open the alert in Azure Portal → Monitor → Alerts
- Set the alert state to **Acknowledged** with your name
- Create an incident record (JIRA/ADO work item) with the alert URL

### 3. Diagnose

Use the relevant runbook:

| Symptom | Runbook |
|---|---|
| Pod CrashLoopBackOff | [pod-crashloop.md](../runbooks/pod-crashloop.md) |
| Node NotReady | [node-not-ready.md](../runbooks/node-not-ready.md) |
| High CPU/Memory | [high-cpu-memory.md](../runbooks/high-cpu-memory.md) |
| State lock stuck | [state-lock.md](../runbooks/state-lock.md) |
| SQL unreachable | [sql-unreachable.md](../runbooks/sql-unreachable.md) |

### 4. Mitigate

Apply the immediate fix from the runbook. The goal is to restore service, not necessarily to fix the root cause during the incident.

Acceptable mitigations:
- Restarting pods
- Draining and deleting nodes
- Force-unlocking Terraform state
- Rolling back to a previous Terraform state version

### 5. Resolve

- Verify the service is healthy (metrics return to normal, alert resolves)
- Set the alert state to **Resolved** in Azure Monitor
- Update the incident record with what was done

### 6. Post-Incident Review

For SEV-0 and SEV-1: a postmortem is required within 5 business days.  
For SEV-2: optional but recommended.

Use the [postmortem template](postmortem-template.md).

---

## Communication

| Severity | Who to Notify | Channel |
|---|---|---|
| SEV-0 | Full team + management | Immediate call/message |
| SEV-1 | Team lead + on-call | Message + email |
| SEV-2 | On-call only | Email (automatic from action group) |
| SEV-3 | Next standup | Mention in daily standup |

---

## Incident Log

Keep a running log of incidents. Suggested format:

| Date | ID | Severity | Title | Duration | RCA | Postmortem |
|---|---|---|---|---|---|---|
| 2025-05-27 | INC-001 | SEV-2 | State lock stuck in prod pipeline | 20 min | Pipeline agent crash | No |

---

## Common Mitigations by Component

### AKS
- CrashLoop: `kubectl delete pod <pod>` or `kubectl rollout restart deployment/<name>`
- NodeNotReady: cordon + drain + delete node
- OOMKilled: coordinate with app team to increase memory limits

### SQL
- Unreachable: check DNS (nslookup from pod), then NSG, then private endpoint
- High CPU: identify top queries in Query Performance Insight

### Key Vault
- Unavailable: check Azure Service Health first — KV is PaaS, infra team cannot self-heal
- Auth errors: check workload identity chain (for AKS) or managed identity (for App Service)

### Terraform / Pipeline
- State lock: `terraform force-unlock <id>`
- Plan drift after partial apply: re-run apply
- Security scan failure: check Checkov/tfsec report artifact
