# Troubleshooting (Onboarding)

Common issues when getting started with this project.

---

## Terraform Init Fails

### "Storage account not found" or "Authorization failed"

```
Error: Failed to get existing workspaces: ...
```

**Cause:** Not logged into the right Azure subscription.

```bash
az account show   # Verify this is the right subscription
az account set --subscription <correct-subscription-id>
terraform init    # Retry
```

### "Terraform version does not meet version constraint"

```
Error: The currently running version of Terraform doesn't meet the version requirement
```

**Fix:** Install Terraform 1.9.5 exactly. Use [tfenv](https://github.com/tfutils/tfenv) to manage multiple versions.

---

## Terraform Plan Fails

### "Provider configuration not present"

You ran `terraform plan` without running `terraform init` first.

```bash
terraform init
terraform plan
```

### "Resource group does not exist"

The environment has never been deployed. Run the pipeline, or apply with the correct service principal credentials.

### "Error: Invalid function argument"

Usually a variable type mismatch — check that the value in `terraform.tfvars` matches the type defined in `variables.tf`.

---

## Azure CLI Issues

### "az login" opens the wrong browser or doesn't work

```bash
az login --use-device-code
# Follow the instructions to authenticate at https://microsoft.com/devicelogin
```

### "Your Azure credentials have not been set up"

```bash
az account show   # Verify you are logged in
az login          # Re-authenticate
```

---

## kubectl Access Issues

### "Error from server (Forbidden): nodes is forbidden"

You are authenticated but don't have the right RBAC role. Request `Azure Kubernetes Service RBAC Reader` or higher on the AKS cluster from your team lead.

### "Unable to connect to the server: dial tcp..."

Your kubeconfig is pointing to the wrong cluster or the AKS API endpoint is not reachable.

```bash
# Re-fetch credentials
az aks get-credentials --name aks-prod-public --resource-group rg-prod-infra --overwrite-existing

# Test connectivity
kubectl cluster-info
```

---

## ADO Pipeline Issues

### "Pipeline is waiting for a resource" / variable group permission

The pipeline needs access to the `spn-credentials` or `prod-aks-config` variable group. An ADO admin needs to approve the pipeline's access to the group: **Pipelines → Library → Variable group → Pipeline permissions**.

### "No hosted agents available"

ADO Microsoft-hosted agent pool is at capacity. Wait and retry, or check ADO service health.

### Checkov step downloads Docker image for every run

This is expected on Microsoft-hosted agents (stateless). If this is slow, consider using a self-hosted agent with Docker pre-cached.

---

## ACR Issues

### "unauthorized: authentication required" when pulling an image

```bash
# Re-authenticate to ACR
az acr login --name acrsharedinc001

# If using Docker directly
docker login acrsharedinc001.azurecr.io
```

### "manifest unknown" — image tag doesn't exist

The image hasn't been pushed yet. Check the image tags in ACR:

```bash
az acr repository show-tags --name acrsharedinc001 --repository aed-backend --output table
```

---

## More Detailed Troubleshooting

For runtime issues (not onboarding), see the operations runbooks:

- [Pod CrashLoopBackOff](../operations/runbooks/pod-crashloop.md)
- [Node Not Ready](../operations/runbooks/node-not-ready.md)
- [SQL Unreachable](../operations/runbooks/sql-unreachable.md)
- [State Lock](../operations/runbooks/state-lock.md)
