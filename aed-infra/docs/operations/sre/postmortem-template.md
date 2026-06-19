# Postmortem Template

Copy this template for every SEV-0 and SEV-1 incident. Postmortems are blameless — the goal is to find systemic improvements, not to assign fault.

---

## Incident Details

| Field | Value |
|---|---|
| **Incident ID** | INC-XXX |
| **Date** | YYYY-MM-DD |
| **Severity** | SEV-0 / SEV-1 |
| **Duration** | X hours Y minutes |
| **Affected Services** | (e.g., Production AKS, SQL Database) |
| **Author** | Your name |
| **Review Date** | YYYY-MM-DD |

---

## Summary

*One paragraph describing what happened, what the user impact was, and how it was resolved.*

---

## Impact

| Metric | Value |
|---|---|
| Duration of user impact | |
| Services affected | |
| Error rate during incident | |
| Estimated users affected | |

---

## Timeline

All times in UTC.

| Time (UTC) | Event |
|---|---|
| HH:MM | Alert fired |
| HH:MM | On-call acknowledged |
| HH:MM | Root cause identified |
| HH:MM | Mitigation applied |
| HH:MM | Service restored |
| HH:MM | Incident resolved |

---

## Root Cause

*Describe the technical root cause. Be specific.*

Example: "The VMSS node pool was in an unhealthy state due to a failed disk operation during an Azure platform maintenance event. The AKS control plane did not automatically recover the node within the expected 10-minute window."

---

## Contributing Factors

*List things that made the incident worse or delayed detection/recovery.*

- No auto-remediation for node replacement (manual drain+delete required)
- Alert fired 5 minutes after node went NotReady — detection delay could be reduced
- Runbook was incomplete — drain command did not include `--delete-emptydir-data`

---

## What Went Well

*List things that worked as expected.*

- Alert fired correctly and notified on-call immediately
- Runbook guided diagnosis effectively
- Node replacement completed within 4 minutes of deletion

---

## Action Items

| Action | Owner | Priority | Due Date | Status |
|---|---|---|---|---|
| Add `--delete-emptydir-data` to drain command in runbook | Infra team | Low | YYYY-MM-DD | Open |
| Enable cluster autoscaler for app pool for automatic node replacement | Infra team | Medium | YYYY-MM-DD | Open |
| Add VMSS instance health monitoring | Infra team | Medium | YYYY-MM-DD | Open |

---

## Lessons Learned

*Key takeaways that should inform future decisions.*

1. ...
2. ...
3. ...

---

*Filed by: [Name] on [Date]*
