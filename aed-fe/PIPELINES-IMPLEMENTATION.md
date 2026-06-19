# Frontend Pipeline Implementation Summary

Complete CI/CD pipeline structure created for the frontend application.

## Created Files

### Pipeline Definitions
1. **pipelines/dev-frontend-pipeline.yml** - Development CI pipeline
   - Triggers on dev/develop/feature branches
   - 4 stages: Test → Build → SecurityScan → PushACR
   - Timestamp-based tagging (YYYYMMDD.BuildId)

2. **pipelines/prod-frontend-pipeline.yml** - Production CD pipeline
   - Manual trigger
   - 2 stages: ResolveTag → DeployAKS
   - Deploys to AKS using Helm

### Pipeline Templates

**Stages:**
3. **pipelines/templates/stages/test.yml** - Pytest execution with coverage
4. **pipelines/templates/stages/build-with-tag.yml** - Docker build with timestamp tagging
5. **pipelines/templates/stages/security-scan.yml** - Trivy + Docker Scout scanning
6. **pipelines/templates/stages/push-acr-dev.yml** - Push to ACR with dual tags
7. **pipelines/templates/stages/resolve-image-tag.yml** - Resolve latest ACR tag
8. **pipelines/templates/stages/deploy-helm.yml** - Helm deployment to AKS

**Variables:**
9. **pipelines/templates/variables/dev.yml** - Development environment variables
10. **pipelines/templates/variables/prod.yml** - Production environment variables

### Tests
11. **tests/__init__.py** - Test package initialization
12. **tests/conftest.py** - Pytest fixtures (app, client)
13. **tests/test_app.py** - 5 application tests
14. **pytest.ini** - Pytest configuration

### Configuration
15. **requirements-dev.txt** - Development and test dependencies
16. **.gitignore** - Updated with test artifacts

### Documentation
17. **pipelines/README.md** - Comprehensive pipeline documentation
18. **tests/README.md** - Test documentation

## Pipeline Architecture

### Development Flow
```
Commit → Test → Build → SecurityScan → PushACR
         ↓       ↓        ↓             ↓
       pytest  Docker   Trivy        ACR
              Image    + Scout     (2 tags)
```

### Production Flow
```
Manual → ResolveTag → DeployAKS
Trigger    ↓           ↓
         ACR         Helm
        Query      Install
```

## Image Tagging

**Development:**
- Format: `YYYYMMDD.BuildId` (e.g., `20260523.12345`)
- Also tagged as: `latest`
- Repository: `acrsharedinc001.azurecr.io/aed-frontend`

**Production:**
- Automatically resolves latest timestamp tag from ACR
- Manual override available via `imageTag` variable

## Helm Deployment Strategy

**Hardcoded in values.yaml:**
- Image repository: `acrsharedinc001.azurecr.io/aed-frontend`
- Backend API URL: `http://aed-backend.backend.svc.cluster.local:80`
- Ingress enabled (public access)

**Overridden by Pipeline:**
- Only `image.tag` (dynamic)

**Namespaces:**
- Dev: `frontend-dev`
- Prod: `frontend`

## Test Coverage

5 test cases covering:
- ✅ Home page GET request
- ✅ Successful form submission
- ✅ Backend connection errors
- ✅ Backend API errors
- ✅ Configuration validation

## Key Features

### 1. Clean Architecture
- Template-based pipeline structure
- Reusable stage templates
- Parameterized configurations
- Clear separation of dev/prod

### 2. Quality Gates
- Automated testing before build
- Security scanning (Trivy + Docker Scout)
- Test results published to Azure DevOps
- Coverage tracking

### 3. Traceability
- Timestamp-based image tags
- Build metadata in Docker labels
- Pipeline artifacts (test results, scan reports)
- Git commit tracking

### 4. Production Ready
- Minimal Helm overrides
- Automated tag resolution
- Health checks after deployment
- Ingress configuration for public access

### 5. Developer Friendly
- Local test execution
- Comprehensive documentation
- Clear variable names
- Detailed pipeline logs

## Variable Groups Required

### spn-credentials
- `client-id` - Azure service principal client ID
- `client-secret` - Azure service principal secret
- `tenant-id` - Azure AD tenant ID
- `subs-id` - Azure subscription ID

### prod-aks-config (from Terraform)
- `AKS_CLUSTER_NAME` - AKS cluster name
- `AKS_RESOURCE_GROUP` - AKS resource group
- `ACR_LOGIN_SERVER` - ACR login server

## Service Connections Required

- **dev-az-connection** - Azure subscription service connection
- **dockerHubConnection** - Docker Hub (for Docker Scout scanning)

## Pipeline Comparison: Frontend vs Backend

| Feature | Frontend | Backend |
|---------|----------|---------|
| **Test Cases** | 5 tests | 26 tests |
| **Dependencies** | Flask, requests | Flask, pyodbc, Azure SDK |
| **External Services** | Backend API | SQL DB + Key Vault |
| **Helm Overrides** | image.tag only | image.tag + workload identity |
| **Ingress** | Enabled (public) | Disabled (internal) |
| **Namespaces** | frontend(-dev) | backend(-dev) |

## Next Steps

### To Run Development Pipeline:
```bash
git add aed-fe/
git commit -m "feat: Add frontend CI/CD pipelines"
git push origin dev
```

### To Run Production Pipeline:
1. Ensure dev pipeline has run successfully
2. Navigate to Azure DevOps > Pipelines
3. Select `prod-frontend-pipeline`
4. Click "Run pipeline"
5. Monitor deployment

### To Test Locally:
```bash
cd aed-fe
pip install -r requirements-dev.txt
pytest tests/ -v --cov=. --cov-report=html
```

## Monitoring

### Check Pipeline Status
```bash
# Azure DevOps UI
Pipelines > Recent runs > dev-frontend-pipeline
```

### Check Deployment
```bash
# Pods
kubectl get pods -n frontend

# Service
kubectl get svc -n frontend

# Ingress
kubectl get ingress -n frontend

# Logs
kubectl logs -n frontend -l app.kubernetes.io/name=aed-frontend --tail=50
```

### Check ACR Images
```bash
az acr repository show-tags \
  --name acrsharedinc001 \
  --repository aed-frontend \
  --orderby time_desc \
  --top 10 \
  --output table
```

## Troubleshooting

### Test Failures
- Run locally: `pytest tests/ -v`
- Check Python version: `python --version` (should be 3.12)
- Verify dependencies: `pip list`

### Build Failures
- Check Dockerfile syntax
- Verify base image availability
- Check build context

### Deployment Failures
- Verify AKS connectivity
- Check namespace exists
- Review Helm chart: `helm lint helm/frontend`
- Check pod logs: `kubectl logs -n frontend <pod-name>`

### Backend Connectivity
- Verify backend service: `kubectl get svc -n backend`
- Check backend URL in values.yaml
- Test from pod: `kubectl exec -it -n frontend <pod> -- curl http://aed-backend.backend.svc.cluster.local:80`

## Summary

✅ **Complete pipeline structure created**
- Development pipeline: 4 stages (Test, Build, Scan, Push)
- Production pipeline: 2 stages (Resolve, Deploy)
- Template-based architecture for reusability
- 5 automated tests with coverage tracking
- Security scanning with Trivy and Docker Scout
- Timestamp-based image tagging
- Minimal Helm chart overrides
- Comprehensive documentation

**The frontend pipeline is now aligned with the backend pipeline architecture and ready for use!**
