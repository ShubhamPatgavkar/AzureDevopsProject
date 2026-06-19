# Frontend vs Backend Pipeline Structure

Side-by-side comparison of the complete pipeline architectures.

## Directory Structure

### Backend (aed-be)
```
aed-be/
├── pipelines/
│   ├── dev-backend-pipeline.yml
│   ├── prod-backend-pipeline.yml
│   └── templates/
│       ├── stages/
│       │   ├── test.yml
│       │   ├── build-with-tag.yml
│       │   ├── security-scan.yml
│       │   ├── push-acr-dev.yml
│       │   ├── resolve-image-tag.yml
│       │   └── deploy-helm.yml
│       └── variables/
│           ├── dev.yml
│           └── prod.yml
├── tests/
│   ├── __init__.py
│   ├── conftest.py
│   ├── test_health.py
│   ├── test_customers_api.py
│   └── test_validation.py
├── helm/
│   └── backend/
│       ├── Chart.yaml
│       ├── values.yaml
│       └── templates/
└── app.py (Flask API)
```

### Frontend (aed-fe)
```
aed-fe/
├── pipelines/
│   ├── dev-frontend-pipeline.yml
│   ├── prod-frontend-pipeline.yml
│   └── templates/
│       ├── stages/
│       │   ├── test.yml
│       │   ├── build-with-tag.yml
│       │   ├── security-scan.yml
│       │   ├── push-acr-dev.yml
│       │   ├── resolve-image-tag.yml
│       │   └── deploy-helm.yml
│       └── variables/
│           ├── dev.yml
│           └── prod.yml
├── tests/
│   ├── __init__.py
│   ├── conftest.py
│   └── test_app.py
├── helm/
│   └── frontend/
│       ├── Chart.yaml
│       ├── values.yaml
│       └── templates/
└── app.py (Flask UI)
```

## Pipeline Flow Comparison

### Development Pipeline (Both Services)

```
┌─────────────────────────────────────────────────────────────┐
│                    Development Pipeline                     │
├─────────────────────────────────────────────────────────────┤
│                                                             │
│  Stage 1: Test                                              │
│  ├─ Install dependencies                                    │
│  ├─ Run pytest with coverage                                │
│  ├─ Publish test results                                    │
│  └─ Publish coverage report                                 │
│                                                             │
│  Stage 2: Build                                             │
│  ├─ Generate timestamp tag (YYYYMMDD.BuildId)              │
│  ├─ Build Docker image                                      │
│  ├─ Export to tar file                                      │
│  └─ Publish artifacts                                       │
│                                                             │
│  Stage 3: SecurityScan                                      │
│  ├─ Trivy vulnerability scan                                │
│  └─ Docker Scout scan                                       │
│                                                             │
│  Stage 4: PushACR                                           │
│  ├─ Login to ACR                                            │
│  ├─ Tag image (timestamp + latest)                          │
│  └─ Push to ACR                                             │
│                                                             │
└─────────────────────────────────────────────────────────────┘
```

### Production Pipeline (Both Services)

```
┌─────────────────────────────────────────────────────────────┐
│                   Production Pipeline                       │
├─────────────────────────────────────────────────────────────┤
│                                                             │
│  Stage 1: ResolveTag                                        │
│  ├─ Query ACR for latest image tag                         │
│  ├─ Order by time_desc                                      │
│  └─ Set DEPLOY_TAG variable                                 │
│                                                             │
│  Stage 2: DeployAKS                                         │
│  ├─ Connect to AKS cluster                                  │
│  ├─ Create/verify namespace                                 │
│  ├─ Helm upgrade --install                                  │
│  │  └─ Override: image.tag (+ workload ID for backend)     │
│  └─ Health check                                            │
│                                                             │
└─────────────────────────────────────────────────────────────┘
```

## Pipeline Configuration Comparison

| Configuration | Backend | Frontend |
|---------------|---------|----------|
| **Dev Trigger** | `dev`, `develop`, `feature/*` | `dev`, `develop`, `feature/*` |
| **Path Filter** | `aed-be/**` | `aed-fe/**` |
| **Test Count** | 26 tests (3 files) | 5 tests (1 file) |
| **Coverage** | ~96% | ~85% |
| **Image Name** | `aed-backend` | `aed-frontend` |
| **ACR Repo** | `acrsharedinc001.azurecr.io/aed-backend` | `acrsharedinc001.azurecr.io/aed-frontend` |
| **Dev Namespace** | `backend-dev` | `frontend-dev` |
| **Prod Namespace** | `backend` | `frontend` |
| **App Port** | 5000 | 3000 |

## Helm Deployment Comparison

### Backend Helm Overrides
```yaml
# Overridden by pipeline
image.tag: $(imageTag)
serviceAccount.annotations."azure.workload.identity/client-id": $(BACKEND_WORKLOAD_IDENTITY_CLIENT_ID)

# Hardcoded in values.yaml
image.repository: acrsharedinc001.azurecr.io/aed-backend
keyVault.url: https://aed-prod-key-vault.vault.azure.net/
database.host: my-prod-sql-server.database.windows.net
database.name: prod_db
```

### Frontend Helm Overrides
```yaml
# Overridden by pipeline
image.tag: $(imageTag)

# Hardcoded in values.yaml
image.repository: acrsharedinc001.azurecr.io/aed-frontend
backend.apiUrl: http://aed-backend.backend.svc.cluster.local:80
ingress.enabled: true
```

## Test Coverage Comparison

### Backend Tests (26 total)
```
tests/
├── test_health.py (5 tests)
│   ├── Home endpoint
│   ├── DB health check (success/failure)
│   └── Query failure scenarios
│
├── test_customers_api.py (11 tests)
│   ├── Customer creation (success)
│   ├── Field validations (4 fields)
│   ├── Customer retrieval
│   └── Error handling
│
└── test_validation.py (10 tests)
    ├── Input validation
    ├── Edge cases
    └── HTTP method validation
```

### Frontend Tests (5 total)
```
tests/
└── test_app.py (5 tests)
    ├── Home GET request
    ├── Form submission (success)
    ├── Backend connection errors
    ├── Backend API errors
    └── Configuration validation
```

## Variable Groups

### Common (Both Services)
```yaml
spn-credentials:
  - client-id
  - client-secret
  - tenant-id
  - subs-id
```

### Backend Specific
```yaml
prod-aks-config:
  - AKS_CLUSTER_NAME
  - AKS_RESOURCE_GROUP
  - SQL_SERVER_FQDN
  - SQL_DATABASE_NAME
  - KEY_VAULT_URL
  - BACKEND_WORKLOAD_IDENTITY_CLIENT_ID  # ← Backend only
  - ACR_LOGIN_SERVER
```

### Frontend Specific
```yaml
prod-aks-config:
  - AKS_CLUSTER_NAME
  - AKS_RESOURCE_GROUP
  - ACR_LOGIN_SERVER
  # No workload identity needed
```

## Security Configuration

### Backend
- ✅ Workload Identity (for Key Vault access)
- ✅ Federated credentials
- ✅ RBAC roles (Key Vault Secrets User)
- ✅ No ingress (internal only)
- ✅ Network policies

### Frontend
- ✅ Standard service account
- ✅ No workload identity needed
- ✅ Ingress enabled (public access)
- ✅ CORS configuration
- ✅ Network policies

## Image Tagging (Identical)

### Both Services Use:
```
Development:
  - Format: YYYYMMDD.BuildId
  - Example: 20260523.12345
  - Also: "latest"

Production:
  - Resolved from ACR
  - Latest timestamp tag
  - Manual override available
```

## Service Communication

```
┌──────────────────────────────────────────────────────────┐
│                     AKS Cluster                          │
├──────────────────────────────────────────────────────────┤
│                                                          │
│  ┌─────────────────────┐                                │
│  │  Ingress Controller │                                │
│  └──────────┬──────────┘                                │
│             │                                            │
│             ↓                                            │
│  ┌──────────────────────┐                               │
│  │  Frontend (Public)   │                               │
│  │  Namespace: frontend │                               │
│  │  Port: 3000          │                               │
│  └──────────┬───────────┘                               │
│             │                                            │
│             │ HTTP Call                                  │
│             │ http://aed-backend.backend.svc.local:80   │
│             │                                            │
│             ↓                                            │
│  ┌──────────────────────┐      ┌─────────────────────┐ │
│  │  Backend (Internal)  │ ───► │   Azure Key Vault   │ │
│  │  Namespace: backend  │      │   (Workload ID)     │ │
│  │  Port: 5000          │      └─────────────────────┘ │
│  └──────────┬───────────┘                               │
│             │                                            │
│             ↓                                            │
│  ┌──────────────────────┐                               │
│  │   Azure SQL DB       │                               │
│  │   (Private Endpoint) │                               │
│  └──────────────────────┘                               │
│                                                          │
└──────────────────────────────────────────────────────────┘
```

## Pipeline Execution Order

### Initial Setup
```
1. Infrastructure Pipeline (aed-infra)
   └─► Creates AKS, SQL, Key Vault, ACR
       └─► Stores outputs in prod-aks-config

2. Backend Dev Pipeline (aed-be)
   └─► Builds & pushes aed-backend image

3. Frontend Dev Pipeline (aed-fe)  ← NEW
   └─► Builds & pushes aed-frontend image

4. Backend Prod Pipeline
   └─► Deploys backend to AKS

5. Frontend Prod Pipeline  ← NEW
   └─► Deploys frontend to AKS
```

## Key Differences

| Aspect | Backend | Frontend |
|--------|---------|----------|
| **Complexity** | High (DB, Key Vault, Identity) | Low (API client only) |
| **External Dependencies** | SQL DB, Key Vault | Backend API |
| **Security** | Workload Identity required | Standard service account |
| **Access** | Internal (ClusterIP) | Public (Ingress) |
| **Test Coverage** | 26 tests (96% coverage) | 5 tests (85% coverage) |
| **Environment Variables** | DB_SERVER, DB_DATABASE, KEY_VAULT_URL | BACKEND_API_URL |
| **Helm Overrides** | 2 (tag + clientId) | 1 (tag only) |

## Benefits of Parallel Structure

1. **Consistency**: Same pipeline patterns for both services
2. **Maintainability**: Changes to one can be applied to the other
3. **Scalability**: Easy to add more services with same structure
4. **Training**: Developers familiar with one can work on the other
5. **Reusability**: Template stages shared across services

## Usage Examples

### Trigger Both Dev Pipelines
```bash
# Make changes to both services
git add aed-be/ aed-fe/
git commit -m "feat: Update both services"
git push origin dev

# Both pipelines trigger automatically
# Backend: aed-be dev pipeline
# Frontend: aed-fe dev pipeline
```

### Deploy Both to Production
```bash
# 1. Deploy backend first (has database, dependencies)
# Azure DevOps → prod-backend-pipeline → Run

# 2. Deploy frontend (depends on backend)
# Azure DevOps → prod-frontend-pipeline → Run
```

### Check Both Services
```bash
# Backend
kubectl get pods -n backend
kubectl get svc -n backend

# Frontend
kubectl get pods -n frontend
kubectl get svc -n frontend
kubectl get ingress -n frontend

# Test frontend → backend communication
kubectl exec -it -n frontend <pod> -- curl http://aed-backend.backend.svc.cluster.local:80
```

## Summary

✅ **Frontend pipeline structure is now complete and mirrors the backend architecture**

- Same 4-stage dev pipeline structure
- Same 2-stage prod pipeline structure
- Consistent template organization
- Parallel test infrastructure
- Aligned naming conventions
- Clean, maintainable code

**Both services now have production-ready CI/CD pipelines!** 🚀
