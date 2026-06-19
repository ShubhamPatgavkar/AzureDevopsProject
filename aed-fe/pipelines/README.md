# Frontend CI/CD Pipelines

This directory contains Azure DevOps pipeline definitions for the frontend application.

## Pipeline Structure

```
pipelines/
├── dev-frontend-pipeline.yml      # Dev CI pipeline
├── prod-frontend-pipeline.yml     # Prod CD pipeline
└── templates/
    ├── stages/
    │   ├── test.yml              # Test stage
    │   ├── build-with-tag.yml    # Build with timestamp tagging
    │   ├── security-scan.yml     # Trivy + Docker Scout scanning
    │   ├── push-acr-dev.yml      # Push to ACR
    │   ├── resolve-image-tag.yml # Resolve latest ACR tag
    │   └── deploy-helm.yml       # Helm deployment to AKS
    └── variables/
        ├── dev.yml               # Development variables
        └── prod.yml              # Production variables
```

## Pipelines

### Development Pipeline (`dev-frontend-pipeline.yml`)

**Triggers:**
- Branches: `dev`, `develop`, `feature/*`
- Path filter: `aed-fe/**`

**Stages:**
1. **Test** - Run pytest with coverage
2. **Build** - Build Docker image with timestamp tag (YYYYMMDD.BuildId)
3. **SecurityScan** - Scan with Trivy and Docker Scout
4. **PushACR** - Push to ACR with timestamp tag + 'latest'

**Variable Groups:**
- `spn-credentials` - Azure service principal credentials

**Outputs:**
- Docker image: `acrsharedinc001.azurecr.io/aed-frontend:YYYYMMDD.BuildId`
- Also tagged: `acrsharedinc001.azurecr.io/aed-frontend:latest`

### Production Pipeline (`prod-frontend-pipeline.yml`)

**Trigger:** Manual

**Stages:**
1. **ResolveTag** - Get latest image tag from ACR
2. **DeployAKS** - Deploy to AKS using Helm

**Variable Groups:**
- `spn-credentials` - Azure service principal credentials
- `prod-aks-config` - AKS cluster details from Terraform

**Dependencies:**
- Requires dev pipeline to have pushed at least one image
- Uses Terraform outputs from infrastructure pipeline

## Image Tagging Strategy

### Development
- Format: `YYYYMMDD.BuildId`
- Example: `20260523.12345`
- Also tagged as: `latest`
- Provides traceability and rollback capability

### Production
- Automatically resolves latest timestamp tag from ACR
- Excludes 'latest' tag from resolution
- Can manually specify a tag via `imageTag` variable

## Helm Deployment

### Frontend Specific Configuration

**Hardcoded in values.yaml:**
- Image repository: `acrsharedinc001.azurecr.io/aed-frontend`
- Backend API URL: `http://aed-backend.backend.svc.cluster.local:80`
- Ingress enabled for public access

**Overridden by Pipeline:**
- `image.tag` - Dynamic image tag from ACR

**Namespaces:**
- Dev: `frontend-dev`
- Prod: `frontend`

## Usage

### Run Development Pipeline

```bash
# Pipeline runs automatically on commit to dev/develop/feature branches
git push origin dev
```

### Run Production Pipeline

1. Navigate to Azure DevOps Pipelines
2. Select `prod-frontend-pipeline`
3. Click "Run pipeline"
4. (Optional) Specify image tag or leave empty for latest
5. Click "Run"

### Specify Custom Image Tag

```yaml
# In Azure DevOps UI when running prod pipeline
variables:
  imageTag: '20260523.12345'  # Use specific build
```

### Override Namespace (Dev)

Modify `dev.yml`:
```yaml
- name: namespace
  value: frontend-dev-custom
```

## Prerequisites

### Azure DevOps Variable Groups

**spn-credentials:**
- `client-id`
- `client-secret`
- `tenant-id`
- `subs-id`

**prod-aks-config** (created by Terraform pipeline):
- `AKS_CLUSTER_NAME`
- `AKS_RESOURCE_GROUP`
- `ACR_LOGIN_SERVER`

### Service Connections

- `dev-az-connection` - Azure subscription
- `dockerHubConnection` - Docker Hub (for Scout scanning)

### ACR Repository

Ensure repository exists:
```bash
az acr repository list --name acrsharedinc001 --output table
```

## Testing Locally

### Run Tests
```bash
cd aed-fe
pip install -r requirements-dev.txt
pytest tests/ -v
```

### Build Image
```bash
docker build -t aed-frontend:test .
docker run -p 3000:3000 -e BACKEND_API_URL=http://localhost:5000 aed-frontend:test
```

### Test with Backend
```bash
# Start backend first
cd aed-be
docker run -p 5000:5000 aed-backend:latest

# Start frontend
cd aed-fe
docker run -p 3000:3000 -e BACKEND_API_URL=http://host.docker.internal:5000 aed-frontend:test
```

## Monitoring

### Pipeline Runs
- Azure DevOps > Pipelines > Recent runs
- View test results, coverage reports, scan results

### Deployments
```bash
# Check pods
kubectl get pods -n frontend

# Check services
kubectl get svc -n frontend

# Check ingress
kubectl get ingress -n frontend

# View logs
kubectl logs -n frontend -l app.kubernetes.io/name=aed-frontend --tail=100
```

### ACR Tags
```bash
az acr repository show-tags \
  --name acrsharedinc001 \
  --repository aed-frontend \
  --orderby time_desc \
  --top 10 \
  --output table
```

## Troubleshooting

### Pipeline Fails at Test Stage
- Check test output in Azure DevOps
- Run tests locally to reproduce
- Verify Python version (3.12)

### Image Not Found in ACR
- Ensure dev pipeline completed successfully
- Check ACR repository exists
- Verify service connection permissions

### Helm Deployment Fails
- Verify AKS credentials
- Check namespace exists
- Review Helm chart syntax: `helm lint helm/frontend`
- Check pod logs for runtime errors

### Backend Connection Issues
- Verify backend service is running: `kubectl get svc -n backend`
- Check backend URL in values.yaml
- Ensure network policies allow traffic

## Security

### Scanning Gates
- **Trivy**: Fails on CRITICAL vulnerabilities with fixes
- **Docker Scout**: Informational, doesn't block pipeline

### Image Best Practices
- Multi-stage build reduces image size
- Non-root user (appuser:1001)
- No secrets in image layers
- Minimal base image (python:3.12-slim)

## Continuous Improvement

### Future Enhancements
- [ ] E2E tests with Selenium/Playwright
- [ ] Performance testing
- [ ] Canary deployments
- [ ] Blue-green deployments
- [ ] Automated rollback on failure
- [ ] Integration tests with live backend

## Support

- **Pipeline Issues**: DevOps team
- **Application Issues**: Development team
- **Infrastructure**: Platform team
