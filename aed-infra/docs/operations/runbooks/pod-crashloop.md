# Runbook: Pod CrashLoopBackOff

**Severity:** High  
**Environments:** Prod (AKS)  
**Alert:** No automatic alert — detected via `kubectl get pods -A`

---

## Identify the Failing Pod

```bash
# List all pods and find ones in CrashLoopBackOff
kubectl get pods -A | grep -E "CrashLoop|Error"

# Or watch in real time
kubectl get pods -n <namespace> -w
```

---

## Step 1 — Get the Crash Reason

```bash
# Current logs (if the pod is still running briefly)
kubectl logs <pod-name> -n <namespace>

# Logs from the PREVIOUS crash (most useful)
kubectl logs <pod-name> -n <namespace> --previous

# Full event history for the pod
kubectl describe pod <pod-name> -n <namespace>
# Look at the "Events" section at the bottom
```

---

## Step 2 — Common Causes and Fixes

### Application Error on Startup

**Signs:** Exit code 1 in `kubectl describe`, application stack trace in logs

**Fix:** The application code or configuration is failing. Check:
- Connection string to SQL (`DB_DRIVER`, `DB_TRUST_CERT` env vars)
- Key Vault connectivity (is the workload identity working?)
- Port configuration (`PORT=5000`)

```bash
# Test Key Vault access from the pod
kubectl exec -it <pod-name> -n backend -- \
  curl -H "Metadata: true" \
  "http://169.254.169.254/metadata/identity/oauth2/token?api-version=2018-02-01&resource=https://vault.azure.net"
```

### OOMKilled (Out of Memory)

**Signs:** Exit code 137, `OOMKilled` in `kubectl describe`

**Fix:** Increase the memory limit in the Helm chart values (app team responsibility):

```yaml
resources:
  limits:
    memory: "512Mi"  # increase this
  requests:
    memory: "256Mi"
```

Check memory trend in Container Insights:
```kql
InsightsMetrics
| where Namespace == "container.azm.ms/pod"
| where Name == "memoryWorkingSetBytes"
| where Tags has "backend"
| summarize avg(Val) by bin(TimeGenerated, 1m)
| render timechart
```

### ImagePullBackOff / ErrImagePull

**Signs:** Cannot pull image from ACR

See the [ACR setup doc](../../infrastructure/azure/acr-setup.md) troubleshooting section.

### Liveness/Readiness Probe Failing

**Signs:** `Liveness probe failed: Get http://...: connection refused`

The application starts but doesn't listen on the expected port, or the health endpoint returns non-200.

**Fix:** Verify the pod listens on the correct port:
```bash
kubectl exec -it <pod-name> -n <namespace> -- netstat -tlnp
```

---

## Step 3 — If the Pod Won't Start at All

```bash
# Delete the pod — Kubernetes will recreate it
kubectl delete pod <pod-name> -n <namespace>

# If that doesn't help, scale down and back up
kubectl scale deployment <deployment-name> -n <namespace> --replicas=0
kubectl scale deployment <deployment-name> -n <namespace> --replicas=2
```

---

## Escalation

If none of the above resolves the issue within 30 minutes, escalate to the application team — the root cause is likely in application code, not infrastructure.
