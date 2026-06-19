# AED Frontend Helm Chart

Helm chart for deploying the AED Frontend web application to Azure Kubernetes Service (AKS).

## Architecture

This frontend service:
- Runs as a Flask-based web application
- Publicly accessible via NGINX Ingress Controller
- Connects to Backend API via ClusterIP service (internal)
- Exposes port 3000 internally, port 80 via service
- Supports auto-scaling based on CPU/Memory
- Deployed across multiple nodes for high availability

### Network Flow

```
Internet (HTTPS)
   ↓
NGINX Ingress Controller (LoadBalancer)
   ↓
Frontend Service (ClusterIP)
   ↓
Frontend Pods (port 3000)
   ↓
Backend Service (ClusterIP - internal)
   ↓
Backend Pods
```

## Prerequisites

- Kubernetes cluster (AKS) with NGINX Ingress Controller installed
- Azure Container Registry (ACR) access
- DNS configured to point to Ingress Controller
- Backend service deployed and accessible

## Installation

```bash
helm install aed-frontend . \
  --namespace prod \
  --create-namespace \
  --values values.yaml
```

### Override Specific Values

```bash
helm install aed-frontend . \
  --namespace prod \
  --create-namespace \
  --values values.yaml \
  --set image.tag=v1.2.3 \
  --set ingress.hosts[0].host=myapp.example.com
```

## Upgrade

```bash
helm upgrade aed-frontend . \
  --namespace prod \
  --values values.yaml
```

## Configuration

### Key Values

| Parameter | Description | Default |
|-----------|-------------|---------|
| `replicaCount` | Number of pod replicas | `2` |
| `image.repository` | Container image repository | `acrsharedinc001.azurecr.io/aed-frontend` |
| `image.tag` | Container image tag | `v1` |
| `service.type` | Kubernetes service type | `ClusterIP` |
| `service.port` | Service port | `80` |
| `service.targetPort` | Container port | `3000` |
| `backend.apiUrl` | Backend API URL | `http://aed-backend.prod.svc.cluster.local:80` |
| `ingress.enabled` | Enable Ingress | `true` |
| `ingress.className` | Ingress class name | `nginx` |
| `ingress.hosts[0].host` | Hostname for Ingress | `aed-app.example.com` |
| `autoscaling.enabled` | Enable HPA | `true` |
| `autoscaling.minReplicas` | Minimum replicas | `2` |
| `autoscaling.maxReplicas` | Maximum replicas | `10` |

### Ingress Configuration

Update `values.yaml` with your domain:

```yaml
ingress:
  enabled: true
  className: "nginx"
  hosts:
    - host: your-domain.com
      paths:
        - path: /
          pathType: Prefix
  tls:
    - secretName: aed-frontend-tls
      hosts:
        - your-domain.com
```

### Backend API Configuration

The frontend connects to the backend service:

```yaml
backend:
  apiUrl: "http://aed-backend.prod.svc.cluster.local:80"
```

Format: `http://<service-name>.<namespace>.svc.cluster.local:<port>`

### ACR Authentication

Create an image pull secret for Azure Container Registry:

```bash
kubectl create secret docker-registry acr-secret \
  --namespace prod \
  --docker-server=acrsharedinc001.azurecr.io \
  --docker-username=<acr-username> \
  --docker-password=<acr-password>
```

Or use Workload Identity/Managed Identity for ACR access (recommended).

## Network Architecture

- **Service Type:** ClusterIP (internal - accessed via Ingress)
- **Ingress:** NGINX Ingress Controller (public access with HTTPS)
- **Frontend → Backend:** Direct pod-to-pod connection via ClusterIP service
- **Egress:** 
  - Backend API (ClusterIP service)
  - DNS resolution (kube-system)
  - HTTPS for external services (if needed)
- **Network Policy:** Enabled - restricts ingress to NGINX controller only

## Auto-scaling

Horizontal Pod Autoscaler (HPA) is enabled by default:
- Scales based on CPU (70%) and Memory (80%) utilization
- Min replicas: 2
- Max replicas: 10

To check HPA status:
```bash
kubectl get hpa -n prod aed-frontend
```

## High Availability

- **Pod Anti-Affinity:** Distributes pods across multiple nodes
- **Pod Disruption Budget:** Ensures at least 1 pod is always available
- **Rolling Updates:** Zero-downtime deployments

## Health Checks

- **Liveness Probe:** HTTP GET `/` every 10s
- **Readiness Probe:** HTTP GET `/` every 5s

## Security

- Runs as non-root user (UID 1000)
- Drops all capabilities
- Network policies restrict traffic
- HTTPS via Ingress with TLS certificate
- Backend communication over internal network only

## SSL/TLS Certificate

### Using cert-manager (recommended)

Install cert-manager and create ClusterIssuer:

```bash
# Install cert-manager
kubectl apply -f https://github.com/cert-manager/cert-manager/releases/download/v1.13.0/cert-manager.yaml

# Create ClusterIssuer for Let's Encrypt
kubectl apply -f - <<EOF
apiVersion: cert-manager.io/v1
kind: ClusterIssuer
metadata:
  name: letsencrypt-prod
spec:
  acme:
    server: https://acme-v02.api.letsencrypt.org/directory
    email: your-email@example.com
    privateKeySecretRef:
      name: letsencrypt-prod
    solvers:
    - http01:
        ingress:
          class: nginx
EOF
```

Certificate will be automatically created by cert-manager annotation in Ingress.

### Using manual certificate

Create TLS secret manually:

```bash
kubectl create secret tls aed-frontend-tls \
  --namespace prod \
  --cert=path/to/tls.crt \
  --key=path/to/tls.key
```

## DNS Configuration

Point your domain to the Ingress Controller's external IP:

```bash
# Get Ingress Controller external IP
kubectl get svc -n ingress-nginx ingress-nginx-controller

# Create A record:
# your-domain.com → <EXTERNAL-IP>
```

## Monitoring

Prometheus annotations are configured for metrics scraping:
- Endpoint: `/metrics`
- Port: `3000`

## Troubleshooting

### Check pod status
```bash
kubectl get pods -n prod -l app.kubernetes.io/name=aed-frontend
```

### View logs
```bash
kubectl logs -n prod -l app.kubernetes.io/name=aed-frontend --tail=100 -f
```

### Check service
```bash
kubectl get svc -n prod aed-frontend
```

### Check ingress
```bash
kubectl get ingress -n prod aed-frontend
kubectl describe ingress -n prod aed-frontend
```

### Test backend connectivity (from frontend pod)
```bash
kubectl exec -it -n prod <frontend-pod-name> -- curl http://aed-backend.prod.svc.cluster.local:80/health
```

### Check TLS certificate
```bash
kubectl get certificate -n prod
kubectl describe certificate -n prod aed-frontend-tls
```

## Uninstall

```bash
helm uninstall aed-frontend --namespace prod
```

## CI/CD Integration

This Helm chart is designed to be deployed via Azure DevOps pipelines:
- Image tags are updated per build
- Ingress hostname can be environment-specific
- Backend API URL configured per environment
