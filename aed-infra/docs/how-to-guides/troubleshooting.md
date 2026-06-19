# Troubleshooting Quick Reference

A fast-lookup index of symptoms, likely causes, and fixes. For deeper recovery procedures see the [Incident Runbook](incident-runbook.md).

---

## Terraform

| Symptom | Likely cause | Fix |
|---|---|---|
| `Error acquiring the state lock` | Previous pipeline crashed while holding the lock | `terraform force-unlock <lock-id>` — ID is in the error message |
| `Backend configuration changed` | Wrong backend key or storage account name in `backend.tf` | Re-check `backend.tf` against actual storage account values; run `terraform init -reconfigure` |
| `Error: No valid credential sources found` | ARM env vars not set / service connection wrong | Confirm `ARM_CLIENT_ID`, `ARM_CLIENT_SECRET`, `ARM_SUBSCRIPTION_ID`, `ARM_TENANT_ID` are exported |
| `Error: A resource with the ID ... already exists` | Resource exists in Azure but not in state | Import it: `terraform import <resource_address> <azure_resource_id>` |
| `Error: Provider produced inconsistent result` | Terraform provider bug or race condition | Retry the apply — usually transient |
| `Error: context deadline exceeded` | Azure API timeout during large apply | Set `-lock-timeout=10m` and retry |
| Plan shows unexpected destroy | Resource replaced due to forced-replace argument or provider update | Review the plan diff carefully; use `lifecycle { prevent_destroy = true }` for critical resources |
| `│ Error: Creating/updating ... (HTTP 409)` | Resource already exists with same name in Azure but not in state | Either import it or rename in Terraform |
| `output ... not found` | Output not defined in the environment's `outputs.tf` | Check `environments/{env}/outputs.tf` for the expected output name |

---

## Azure DevOps Pipelines

| Symptom | Likely cause | Fix |
|---|---|---|
| `TF003: Could not retrieve the list of available versions` | Service connection has wrong permissions | Re-check SPN has Contributor on the subscription; re-verify the service connection in ADO |
| `could not read Username for 'https://...'` | `persistCredentials: true` missing on checkout step | Check `checkout: self` block in the failing template step |
| `Variable group ... could not be found` | Variable group name doesn't match exactly or pipeline lacks permission | Go to Library → variable group → Pipeline permissions → grant access |
| `infracost: authentication failed` | `infracost-api-key` not set in `spn-credentials` variable group | Add/fix the `infracost-api-key` variable |
| Stage skipped after a previous stage failure | `dependsOn` condition evaluates to false | Check the `condition:` on the skipped stage; `succeeded()` skips if upstream failed |
| `Timeout: The operation was canceled` | Pipeline agent hit 60-minute job timeout | Break large operations into smaller steps or increase timeout in the job definition |
| Apply runs but no resources change | Plan artifact is stale or from the wrong run | Check that `plan.yml` published the artifact and `apply.yml` is downloading from the same run |
| Pipeline triggers on wrong branch | Trigger config mismatch | Re-check the `trigger: branches: include:` block in the pipeline YAML |
| Environment approval not requested | ADO environment name doesn't match `environment:` param in `apply.yml` | Ensure the ADO environment name is identical to the string passed as the `environment` parameter |

---

## AKS

| Symptom | Likely cause | Fix |
|---|---|---|
| `kubectl` commands time out | Cluster stopped or kubeconfig stale | `az aks start --name aks-prod-public --resource-group <rg>` then `az aks get-credentials ...` |
| Pod stuck in `Pending` | No nodes available or node pool tainted | `kubectl describe pod <name>` → check Events section for scheduling failure reason |
| Pod stuck in `ImagePullBackOff` | ACR not attached to AKS or image tag missing | `az aks check-acr --name aks-prod-public --acr acrsharedinc001.azurecr.io` |
| Pod stuck in `CrashLoopBackOff` | Application error on startup | `kubectl logs <pod-name> --previous` to see last crash output |
| Pod stuck in `OOMKilled` | Memory limit too low | Increase `resources.limits.memory` in the pod spec; check Container Insights for memory trend |
| `Forbidden` on `kubectl` commands | kubeconfig has expired or wrong cluster | Re-run `az aks get-credentials --overwrite-existing` |
| Node in `NotReady` state | Kernel issue or VM host failure | Cordon + drain + delete the node — AKS VMSS recreates it automatically |
| Workload identity token not issued | Missing OIDC annotation on service account | Check service account has `azure.workload.identity/client-id` annotation; check pod has `azure.workload.identity/use: "true"` label |

---

## Azure SQL

| Symptom | Likely cause | Fix |
|---|---|---|
| App cannot reach SQL server | Private endpoint DNS not resolving | `nslookup <server>.database.windows.net` from a pod — should resolve to `10.x.x.x` (private IP) |
| `Login failed for user '<token-identified principal>'` | Managed identity not added as SQL user | Connect as admin and run `CREATE USER [<managed-identity-name>] FROM EXTERNAL PROVIDER` |
| `Cannot open server ... The server was not found` | Private DNS zone not linked to VNet | Azure portal → Private DNS Zones → `privatelink.database.windows.net` → Virtual network links |
| Connection refused from outside the VNet | Public network access is disabled (expected) | All access must go through the VNet — there is no public access by design |
| SQL DTU/CPU at 100% | Underprovisioned tier or query problem | Check SQL Insights in Azure portal; consider upgrading from S1 to S2 |
| `Cannot open database ... requested by the login` | Wrong database name in connection string | Check `SQL_DATABASE_NAME` from the `prod-aks-config` variable group |

---

## Key Vault

| Symptom | Likely cause | Fix |
|---|---|---|
| `(Forbidden) Caller is not authorized` from AKS workload | Workload identity chain broken | Check managed identity role assignment on Key Vault; check federated credential subject; check pod service account annotation |
| `(Forbidden) Caller is not authorized` from pipeline | SPN lacks Key Vault permission | Add `Key Vault Administrator` role to the SPN on the Key Vault resource |
| Secret not found | Wrong secret name in code | `az keyvault secret list --vault-name <name>` to see actual secret names |
| Soft-deleted vault blocks Terraform recreation | Vault in soft-delete state with same name | `az keyvault recover --name <name>` or purge it: `az keyvault purge --name <name>` |

---

## Container Registry

| Symptom | Likely cause | Fix |
|---|---|---|
| `unauthorized: authentication required` on push | SPN lacks AcrPush role on ACR | `az role assignment create --assignee <spn> --role AcrPush --scope <acr-resource-id>` |
| `not found` on pull from AKS | Image tag doesn't exist | `az acr repository show-tags --name acrsharedinc001 --repository <repo>` |
| `toomanyrequests` rate limit | Pulling from Docker Hub instead of ACR | Ensure image is pushed to ACR first; update pod spec to use `acrsharedinc001.azurecr.io/...` |

---

## Networking

| Symptom | Likely cause | Fix |
|---|---|---|
| Traffic blocked between subnets | NSG deny rule | Azure portal → NSG → Effective security rules on the NIC/subnet |
| Service endpoint not reachable | Subnet delegation missing | Check `service_delegation` in the `networking` module variables |
| VNet peering broken | Peering state is disconnected | Azure portal → VNet → Peerings → check status; re-create if needed |
| Private endpoint not resolving | DNS zone not linked to VNet | Azure portal → Private DNS Zone → Virtual network links |

---

## Monitoring & Alerts

| Symptom | Likely cause | Fix |
|---|---|---|
| No alerts firing despite obvious problem | `enable_alerts = false` in tfvars | Set `enable_alerts = true` and re-apply |
| Alert fires but no email received | Email not in `alert_email_receivers` | Check the variable group or tfvars for the email list |
| Alert fires too frequently (alert fatigue) | Threshold too low or window too short | Increase `aks_cpu_threshold` or `window_size` in the monitoring module variables |
| Log Analytics not receiving AKS logs | Diagnostic setting not applied | Check `diagnostic-settings.tf` — `enable_aks_monitoring` must be `true` |
| App Insights shows no data | Application SDK not configured or wrong instrumentation key | The SDK must be configured in the application code itself using the `instrumentation_key` output from the monitoring module |

---

## Quick Diagnostic Commands

```bash
# --- Terraform ---
terraform state list                              # list all managed resources
terraform state show <resource>                   # inspect a specific resource's state
terraform plan -refresh-only                      # detect drift without planning changes
terraform force-unlock <lock-id>                  # remove a stuck state lock

# --- AKS ---
az aks get-credentials --name aks-prod-public --resource-group <rg> --overwrite-existing
kubectl get nodes -o wide                         # node status
kubectl get pods -A                               # all pods across all namespaces
kubectl describe pod <name> -n <namespace>        # full pod event log
kubectl logs <pod> --previous                     # logs from last crash
az aks check-acr --name aks-prod-public --resource-group <rg> --acr acrsharedinc001.azurecr.io

# --- SQL ---
nslookup my-prod-sql-server.database.windows.net  # run from inside the VNet (AKS pod)
az sql db show --server my-prod-sql-server --resource-group <rg> --name prod_db --query "status"

# --- Networking ---
az network nsg show --name <nsg-name> --resource-group <rg> --query "securityRules"

# --- State storage ---
az storage blob show \
  --account-name staedptfstateinc001 \
  --container-name tfstate \
  --name prod.terraform.tfstate \
  --query "properties.lease"                      # check if state lock exists
```
