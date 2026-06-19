# Frontend Helm Chart - Quick Deployment Guide

## 📁 Folder Structure

```
aed-fe/helm/frontend/
├── Chart.yaml                      # Chart metadata
├── values.yaml                     # Configuration values
├── .helmignore                     # Files to ignore in package
├── README.md                       # Full documentation
│
└── templates/
    ├── _helpers.tpl                # Template helpers
    ├── NOTES.txt                   # Post-install information
    ├── deployment.yaml             # Frontend deployment
    ├── service.yaml                # ClusterIP service
    ├── ingress.yaml                # NGINX Ingress (public access)
    ├── serviceaccount.yaml         # Service account
    ├── configmap.yaml              # Application configuration
    ├── hpa.yaml                    # Horizontal Pod Autoscaler
    ├── pdb.yaml                    # Pod Disruption Budget
    └── networkpolicy.yaml          # Network policies
```

## 🏗️ Architecture Alignment

Based on your architecture diagram:

✅ **Ingress Controller (NGINX)** - Public access via LoadBalancer  
✅ **Frontend Service (ClusterIP)** - Internal service  
✅ **Frontend → Backend** - Pod-to-pod via ClusterIP service  
✅ **HTTPS/TLS** - Ingress with cert-manager  
✅ **Multi-Node Deployment** - Pod anti-affinity distributes across nodes  
✅ **Auto-scaling** - HPA based on CPU/Memory  
✅ **ACR Integration** - Pulls from acrsharedinc001.azurecr.io  

### Network Flow

```
Internet (Port 80/443)
   ↓
Public Load Balancer
   ↓
NGINX Ingress Controller
   ↓
Frontend Service (ClusterIP)
   ↓
Frontend Pods (port 3000)
   ↓
Backend Service (ClusterIP - internal)
```

## 🔐 Prerequisites

### 1. NGINX Ingress Controller

```bash
# Install NGINX Ingress Controller
helm repo add ingress-nginx https://kubernetes.github.io/ingress-nginx
helm repo update

helm install ingress-nginx ingress-nginx/ingress-nginx \
  --namespace ingress-nginx \
  --create-namespace \
  --set controller.service.type=LoadBalancer \
  --set controller.service.annotations."service\.beta\.kubernetes\.io/azure-load-balancer-health-probe-request-path"=/healthz
```

### 2. DNS Configuration

```bash
# Get Ingress Controller external IP
kubectl get svc -n ingress-nginx ingress-nginx-controller

# Create DNS A record pointing your domain to this IP
# Example: aed-app.example.com → <EXTERNAL-IP>
```

### 3. cert-manager (Optional - for automatic SSL)

```bash
# Install cert-manager
kubectl apply -f https://github.com/cert-manager/cert-manager/releases/download/v1.13.0/cert-manager.yaml

# Create ClusterIssuer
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

### 4. ACR Pull Secret

```bash
kubectl create secret docker-registry acr-secret \
  --namespace prod \
  --docker-server=acrsharedinc001.azurecr.io \
  --docker-username=<sp-id> \
  --docker-password=<sp-password>
```

## 🚀 Deployment

### Update values.yaml

```yaml
# Update these values:
ingress:
  hosts:
    - host: your-domain.com  # Your actual domain
      paths:
        - path: /
          pathType: Prefix
  tls:
    - secretName: aed-frontend-tls
      hosts:
        - your-domain.com

backend:
  apiUrl: "http://aed-backend.prod.svc.cluster.local:80"  # Backend service URL
```

### Deploy Frontend

```bash
helm install aed-frontend ./helm/frontend \
  --namespace prod \
  --create-namespace \
  --values ./helm/frontend/values.yaml
```

### Or with overrides:

```bash
helm install aed-frontend ./helm/frontend \
  --namespace prod \
  --create-namespace \
  --values ./helm/frontend/values.yaml \
  --set image.tag=v2.0 \
  --set ingress.hosts[0].host=myapp.example.com \
  --set backend.apiUrl=http://aed-backend.prod.svc.cluster.local:80
```

## 📊 Default Configuration

| Setting | Value |
|---------|-------|
| Replicas | 2 |
| CPU Request | 100m |
| CPU Limit | 250m |
| Memory Request | 128Mi |
| Memory Limit | 256Mi |
| HPA Min | 2 pods |
| HPA Max | 10 pods |
| Container Port | 3000 |
| Service Port | 80 |

## 🔄 CI/CD Integration

Your pipeline should:
1. Build Docker image
2. Push to ACR with tag
3. Deploy using Helm upgrade with dynamic image tag

Example:

```bash
helm upgrade aed-frontend ./helm/frontend \
  --namespace prod \
  --values ./helm/frontend/values.yaml \
  --set image.tag=$BUILD_NUMBER \
  --wait
```

## 📝 Post-Deployment Validation

```bash
# Check pods
kubectl get pods -n prod -l app=aed-frontend

# Check service
kubectl get svc -n prod aed-frontend

# Check ingress
kubectl get ingress -n prod aed-frontend

# Get Ingress external IP
kubectl get svc -n ingress-nginx ingress-nginx-controller

# View logs
kubectl logs -n prod -l app=aed-frontend --tail=50

# Check HPA
kubectl get hpa -n prod

# Test ingress (replace with your domain)
curl -I https://your-domain.com
```

## 🌐 Accessing the Application

Once deployed and DNS is configured:

**Public URL:** https://your-domain.com

**Internal Service URL (from within cluster):**
```
http://aed-frontend.prod.svc.cluster.local:80
```

## 🔧 Common Tasks

### Update Backend URL

```bash
helm upgrade aed-frontend ./helm/frontend \
  --namespace prod \
  --reuse-values \
  --set backend.apiUrl=http://aed-backend.prod.svc.cluster.local:80
```

### Scale Replicas

```bash
helm upgrade aed-frontend ./helm/frontend \
  --namespace prod \
  --reuse-values \
  --set replicaCount=5
```

### Update Ingress Domain

```bash
helm upgrade aed-frontend ./helm/frontend \
  --namespace prod \
  --values ./helm/frontend/values.yaml \
  --set ingress.hosts[0].host=new-domain.com \
  --set ingress.tls[0].hosts[0]=new-domain.com
```

### Test Backend Connection (from frontend pod)

```bash
kubectl exec -it -n prod $(kubectl get pod -n prod -l app=aed-frontend -o jsonpath='{.items[0].metadata.name}') -- \
  curl -v http://aed-backend.prod.svc.cluster.local:80/health
```

## 🛠️ Troubleshooting

### Issue: Ingress not accessible

**Check:**
```bash
# 1. Verify Ingress Controller is running
kubectl get pods -n ingress-nginx

# 2. Get external IP
kubectl get svc -n ingress-nginx ingress-nginx-controller

# 3. Check Ingress resource
kubectl describe ingress -n prod aed-frontend

# 4. Verify DNS points to external IP
nslookup your-domain.com
```

### Issue: Certificate not issued

**Check:**
```bash
# 1. Check certificate status
kubectl get certificate -n prod
kubectl describe certificate -n prod aed-frontend-tls

# 2. Check cert-manager logs
kubectl logs -n cert-manager -l app=cert-manager

# 3. Verify ClusterIssuer
kubectl describe clusterissuer letsencrypt-prod
```

### Issue: Can't connect to backend

**Check:**
```bash
# 1. Verify backend service exists
kubectl get svc -n prod aed-backend

# 2. Test from frontend pod
kubectl exec -it -n prod <frontend-pod> -- \
  curl http://aed-backend.prod.svc.cluster.local:80/health

# 3. Check network policy
kubectl get networkpolicy -n prod -o yaml
```

### Issue: 502 Bad Gateway

**Check:**
```bash
# 1. Frontend pods running?
kubectl get pods -n prod -l app=aed-frontend

# 2. Check frontend logs
kubectl logs -n prod -l app=aed-frontend --tail=50

# 3. Check readiness probe
kubectl describe pod -n prod <frontend-pod-name>
```

## 📞 Support

For issues or questions, contact the DevOps team.

## 📚 Related Documentation

- [Backend Helm Chart](../../aed-be/helm/backend/README.md)
- [AKS Documentation](https://docs.microsoft.com/azure/aks/)
- [NGINX Ingress Controller](https://kubernetes.github.io/ingress-nginx/)
- [cert-manager](https://cert-manager.io/)

# To deploy with production values:

  # helm install aed-frontend ./helm/frontend \
  # --namespace prod \
  # --create-namespace \
  # --values ./helm/frontend/values.yaml \
  # --set ingress.hosts[0].host="your-domain.com" \
  # --set ingress.tls[0].hosts[0]="your-domain.com" \
  # --set backend.apiUrl="http://aed-backend.prod.svc.cluster.local:80" \
  # --set image.tag=v1.0



# # Check pods
# kubectl get pods -n prod

# # Check services
# kubectl get svc -n prod

# # Check ingress (for public access)
# kubectl get ingress -n prod