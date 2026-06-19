# Runbook: SQL Unreachable

**Severity:** Critical  
**Alert:** `alert-sql-*-failed-conn-prod` (when failed connections > 10)  
**Symptom:** Application cannot connect to `my-prod-sql-server.database.windows.net`

---

## Quick Diagnostic Checklist

Run these in order. Stop at the first failure — that's your issue.

```bash
# 1. Is the SQL server running?
az sql server show \
  --name my-prod-sql-server \
  --resource-group rg-prod-infra \
  --query "state"
# Expected: "Ready"

# 2. Is the private endpoint in Succeeded state?
az network private-endpoint show \
  --name pe-my-prod-sql-server \
  --resource-group rg-prod-infra \
  --query "provisioningState"
# Expected: "Succeeded"

# 3. Does DNS resolve to a private IP?
# Run from INSIDE the AKS cluster (not your laptop)
kubectl run dns-test --image=busybox --restart=Never --rm -it -- \
  nslookup my-prod-sql-server.database.windows.net
# Expected: Answer should be 10.30.4.x (private IP)
# BAD: Answer is a public IP like 52.x.x.x
```

---

## Failure Scenarios

### DNS Returns Public IP

**Cause:** The private DNS zone (`privatelink.database.windows.net`) is not linked to the prod VNet.

**Fix:**
```bash
# Check if VNet link exists
az network private-dns link vnet list \
  --resource-group rg-prod-infra \
  --zone-name "privatelink.database.windows.net" \
  --query "[].{Name:name, State:provisioningState}" \
  --output table
```

If the link is missing, run `terraform plan` — it will detect the drift and recreate the link on next apply.

If you need an immediate fix before the next pipeline run:
```bash
az network private-dns link vnet create \
  --resource-group rg-prod-infra \
  --zone-name "privatelink.database.windows.net" \
  --name prod-vnet-link \
  --virtual-network <vnet-resource-id> \
  --registration-enabled false
```

### DNS Resolves Correctly but Connection Refused

**Cause:** NSG on `snet-private-endpoints` is blocking TCP port 1433.

**Fix:**
```bash
# Check effective NSG rules
az network nic show-effective-nsg \
  --ids $(az network private-endpoint show \
    --name pe-my-prod-sql-server \
    --resource-group rg-prod-infra \
    --query "networkInterfaces[0].id" -o tsv)
```

Look for a rule blocking port 1433. Add an allow rule via Terraform (update the NSG module in the prod environment).

### Login Failed

**Cause:** Wrong credentials — application is using an outdated password.

The password is stored in Key Vault. Check the app is reading the correct secret:
```bash
# View the secret names in Key Vault
az keyvault secret list --vault-name aed-prod-key-vault --query "[].name" --output table
```

Verify the app is reading `sql-admin-password` (or `sql-connection-string`) using Workload Identity. See [../../infrastructure/azure/managed-identity.md](../../infrastructure/azure/managed-identity.md).

### SQL Server in Paused State

Azure SQL Standard tier does not auto-pause, but if it was manually stopped or there was a platform incident:

```bash
# Azure SQL Standard/Premium tiers don't have pause/resume via CLI
# Check status in portal: SQL Server → Databases → <db-name>
# If status is "Paused" — this requires Azure support for Standard tier
```

---

## App Service DNS (Dev/QA specific)

For dev/qa, App Service requires a specific DNS server setting to resolve private DNS zones. Verify:

```bash
az webapp config appsettings list \
  --name app-backend-dev-002 \
  --resource-group <rg> \
  --query "[?name=='WEBSITE_DNS_SERVER']"
# Expected: "168.63.129.16"
```

If missing, add it in `terraform.tfvars`:
```hcl
backend_app_settings = {
  "WEBSITE_DNS_SERVER" = "168.63.129.16"
}
```

Then re-run the pipeline.

---

## Escalation

If SQL is unreachable for more than 15 minutes and none of the above resolves it:
1. Check [Azure Service Health](https://status.azure.com) for SQL/Central India outage
2. Raise an Azure Support ticket
3. Notify the application team — there is no automatic failover configured (single-region SQL)
