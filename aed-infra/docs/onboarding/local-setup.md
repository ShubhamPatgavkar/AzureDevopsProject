# Local Setup

Get your local machine ready to work with this repository.

---

## Prerequisites

Install the following tools before starting:

| Tool | Required Version | Install |
|---|---|---|
| Terraform | 1.9.5 | [terraform.io/downloads](https://developer.hashicorp.com/terraform/install) |
| Azure CLI | Latest | [aka.ms/installazurecliwindows](https://learn.microsoft.com/en-us/cli/azure/install-azure-cli-windows) |
| Docker | Latest | Required to run Checkov locally |
| kubectl | Latest | `az aks install-cli` after you have AKS access |
| Git | Latest | [git-scm.com](https://git-scm.com/downloads) |

---

## Step 1 — Clone the Repository

```bash
git clone https://dev.azure.com/<org>/<project>/_git/aed-infra
cd aed-infra
```

---

## Step 2 — Authenticate to Azure

```bash
# Login to Azure
az login

# Set the correct subscription
az account set --subscription <subscription-id>

# Verify
az account show
```

---

## Step 3 — Authenticate to ACR (for checking images)

```bash
az acr login --name acrsharedinc001
```

---

## Step 4 — Initialise Terraform for an Environment

```bash
# Navigate to the environment you want to work with
cd environments/dev   # or qa / prod

# Initialise — downloads providers and connects to remote backend
terraform init

# If prompted for backend config, pass these values:
# storage_account_name = staedptfstateinc001
# container_name       = tfstate
# key                  = dev.terraform.tfstate
# resource_group_name  = rg-aedp-shared-inc-001
```

---

## Step 5 — Run a Plan

```bash
terraform plan
```

The plan output shows what Terraform would create, modify, or destroy. Review it before running apply.

---

## Step 6 — Get AKS Credentials (Prod only)

```bash
az aks get-credentials \
  --name aks-prod-public \
  --resource-group rg-prod-infra

kubectl get nodes
```

---

## Environment Variables (Optional)

If you want to avoid being prompted for Azure credentials every time:

```bash
# Set these in your shell profile
export ARM_SUBSCRIPTION_ID="<your-subscription-id>"
export ARM_TENANT_ID="<your-tenant-id>"
# Do NOT export ARM_CLIENT_SECRET — use az login instead
```

---

## Common First-Time Issues

| Issue | Fix |
|---|---|
| `terraform init` fails — "storage account not found" | Check you are authenticated to the correct Azure subscription |
| `az login` opens wrong browser | `az login --use-device-code` |
| `kubectl` commands fail — "Unauthorized" | Re-run `az aks get-credentials` and check your Azure RBAC role assignment |
| `terraform plan` says "no changes" but you expected changes | Check you are in the right environment directory |

See also: [troubleshooting.md](troubleshooting.md)
