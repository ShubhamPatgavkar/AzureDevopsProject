# Workload Identity - How It Works

## Your Question: "I just need Client ID annotation, right?"

**YES! ✅** That's exactly correct. Here's what actually happens:

## The Flow

### 1. Pod Starts
```yaml
# Pod has this label (from deployment)
labels:
  azure.workload.identity/use: "true"

# Service Account has this annotation
annotations:
  azure.workload.identity/client-id: "12345678-abcd-..."
```

### 2. Workload Identity Webhook Injects Token
- AKS Workload Identity webhook sees the label
- Automatically mounts a **projected service account token** into the pod
- Token location: `/var/run/secrets/azure/tokens/azure-identity-token`
- Environment variables automatically set:
  - `AZURE_FEDERATED_TOKEN_FILE`
  - `AZURE_AUTHORITY_HOST`
  - `AZURE_CLIENT_ID` (from Service Account annotation)

### 3. Your Application Code Runs
```python
from azure.identity import DefaultAzureCredential

credential = DefaultAzureCredential()
```

**What happens inside DefaultAzureCredential():**
- Detects it's running in AKS (from environment variables)
- Reads the federated token from the file
- Uses the Client ID from environment

### 4. Application Hits Key Vault
```python
client = SecretClient(vault_url=KEY_VAULT_URL, credential=credential)
db_password = client.get_secret("mysql-password").value
```

**What happens:**
1. SDK sends request to Key Vault with the federated token
2. Key Vault sends token to **Azure AD** for validation
3. Azure AD validates:
   - Token is signed by AKS OIDC issuer ✅
   - Client ID matches your Managed Identity ✅
   - Subject matches federated credential: `system:serviceaccount:prod:aed-backend-sa` ✅
4. Azure AD issues an **access token** for Key Vault
5. Key Vault validates access token and checks RBAC
6. If Managed Identity has "Key Vault Secrets User" role ✅
7. **Secret is returned!** 🎉

## What You Need in Azure (Outside Kubernetes)

1. **User-Assigned Managed Identity**
   ```bash
   az identity create --name aed-backend-identity --resource-group rg-aed-prod
   ```

2. **Federated Identity Credential** (links AKS ServiceAccount to Managed Identity)
   ```bash
   az identity federated-credential create \
     --identity-name aed-backend-identity \
     --resource-group rg-aed-prod \
     --issuer <AKS-OIDC-ISSUER> \
     --subject system:serviceaccount:prod:aed-backend-sa
   ```

3. **Key Vault RBAC** (grant Managed Identity access)
   ```bash
   az role assignment create \
     --role "Key Vault Secrets User" \
     --assignee-object-id <MANAGED-IDENTITY-PRINCIPAL-ID> \
     --scope <KEY-VAULT-ID>
   ```

## What You Need in Kubernetes (Helm Chart)

1. **Service Account with Client ID annotation** ✅
   ```yaml
   serviceAccount:
     annotations:
       azure.workload.identity/client-id: "<YOUR-MANAGED-IDENTITY-CLIENT-ID>"
     labels:
       azure.workload.identity/use: "true"
   ```

2. **KEY_VAULT_URL environment variable** ✅
   ```yaml
   env:
     - name: KEY_VAULT_URL
       value: "https://kv-aed-prod.vault.azure.net/"
   ```

3. **Pod label** (automatically added by deployment template) ✅
   ```yaml
   labels:
     azure.workload.identity/use: "true"
   ```

## Private Endpoint - Required or Optional?

### For Workload Identity to Work:
**❌ NOT Required** - Workload Identity authentication works with public or private endpoints

### For Security Best Practice:
**✅ Recommended** - If your AKS is private, keep Key Vault private too

### Network Flow with Private Endpoint:
```
Pod
 ↓ (HTTPS + Federated Token)
Key Vault Private Endpoint (10.30.5.0/24)
 ↓ (Token validation)
Azure AD
 ↓ (Access Token)
Key Vault Private Endpoint
 ↓ (Secret value)
Pod
```

### Network Flow WITHOUT Private Endpoint:
```
Pod
 ↓ (HTTPS + Federated Token - goes over public IP)
Key Vault Public Endpoint
 ↓ (Token validation)
Azure AD
 ↓ (Access Token)
Key Vault Public Endpoint
 ↓ (Secret value)
Pod
```

**Both work!** Authentication is the same. Private endpoint is for network security.

## Why NOT Store Secrets in values.yaml?

Look at your values.yaml:

```yaml
keyVault:
  secrets:
    dbUsername: "mysql-username"  # ← This is just the KEY NAME in Key Vault
    dbPassword: "mysql-password"  # ← NOT the actual password!

database:
  host: "sql-webapp-prod-001.database.windows.net"  # ← Non-sensitive config
  port: 1433                                         # ← Non-sensitive config
  name: "sqldb-webapp-prod"                         # ← Non-sensitive config
```

**What's stored:**
- ✅ Key Vault secret **names** (e.g., "mysql-username") - NOT sensitive
- ✅ Database **connection info** (host, port, name) - NOT sensitive
- ❌ **Actual credentials** - NOT stored anywhere in Kubernetes!

**Where actual credentials live:**
- Azure Key Vault only
- Retrieved at runtime by your application

## Summary: What's Required vs Optional

### Required (Kubernetes):
1. ✅ Service Account annotation: `azure.workload.identity/client-id`
2. ✅ Service Account label: `azure.workload.identity/use: "true"`
3. ✅ Pod label: `azure.workload.identity/use: "true"`
4. ✅ Environment variable: `KEY_VAULT_URL`

### Required (Azure):
1. ✅ User-Assigned Managed Identity
2. ✅ Federated Identity Credential
3. ✅ Key Vault RBAC (Secrets User role)
4. ✅ Secrets stored in Key Vault

### Optional (Security Best Practice):
1. 🔒 Private Endpoint for Key Vault
2. 🔒 Private Endpoint for Database
3. 🔒 Network Policies
4. 🔒 Private AKS cluster

## Your Application Code - No Changes Needed! ✅

```python
from azure.identity import DefaultAzureCredential
from azure.keyvault.secrets import SecretClient
import os

KEY_VAULT_URL = os.getenv("KEY_VAULT_URL")

credential = DefaultAzureCredential()  # ← Magic happens here!

secret_client = SecretClient(
    vault_url=KEY_VAULT_URL,
    credential=credential
)

# Retrieve secrets at runtime (not from Kubernetes)
db_user = secret_client.get_secret("mysql-username").value
db_password = secret_client.get_secret("mysql-password").value
```

**This code:**
- ✅ Works locally (uses Azure CLI or VS Code login)
- ✅ Works in AKS (uses Workload Identity)
- ✅ No Kubernetes Secrets needed
- ✅ No code changes between environments

---

**You understood it perfectly!** The Client ID annotation is the key. Everything else is either:
- Non-sensitive configuration (DB host, port)
- Secret names for reference (not values)
- Optional security enhancements (private endpoints)
