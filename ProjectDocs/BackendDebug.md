# 1. Connect to AKS
az aks get-credentials --resource-group rg-prod-infra --name aks-prod-public

# 2. Check Helm release
helm list -n backend

# 3. Get Helm chart values (what was actually deployed)
helm get values aed-backend -n backend

# 4. Check Deployment
kubectl get deployment -n backend -o yaml

# 5. Check Pods
kubectl get pods -n backend -o wide

# 6. Check ConfigMap
kubectl get configmap -n backend
kubectl get configmap aed-backend-config -n backend -o yaml

# 7. Describe the pod (shows events/errors)
kubectl describe pod <POD_NAME> -n backend
# Example:
kubectl describe pod $(kubectl get pods -n backend -o name | head -1) -n backend

# 8. Get Pod Logs (MOST IMPORTANT)
kubectl logs -n backend -l app.kubernetes.io/name=aed-backend --tail=200
# Or if above doesn't work:
kubectl logs <POD_NAME> -n backend -c aed-backend --tail=200

# 9. Check Events
kubectl get events -n backend --sort-by='.lastTimestamp'

# 10. Check if image was pulled
kubectl get pods -n backend -o jsonpath='{.items[*].status.containerStatuses[*].imageID}'