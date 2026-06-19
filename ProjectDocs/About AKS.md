

Certainly! Here’s your **Kubernetes AKS architecture** arranged in a clear, professional, and readable format for documentation, presentations, or handover:

---

# **AKS Cluster Architecture Overview**

## **Cluster Information**
| Property             | Value                    |
|----------------------|-------------------------|
| **Cluster Name**     | aks-prod-public         |
| **Kubernetes Version** | 1.35.4                |
| **SKU Tier**         | Standard                |
| **Region**           | Central India           |
| **System Node Pool** | 2 × Standard_B2s_v2     |
| **App Node Pool**    | 2 × Standard_B2s_v2     |
| **Service CIDR**     | 172.16.0.0/16           |
| **Pod CIDR**         | 192.168.0.0/16          |

---

## **Namespaces & Workloads**

### **Ingress**
- **Namespace:** `ingress-nginx`
- **Controller:** `ingress-nginx-controller` (LoadBalancer)
  - **External IPs:** 135.235.178.193 / 4.187.206.233
  - **Exposed Port:** 80 (HTTP)

---

### **Frontend**
- **Namespace:** `frontend`
- **Deployment:** `aed-frontend`
  - **Replicas:** 2 (min) → 10 (max, HPA)
  - **Image:** `acrsharedinc001/aed-frontend`
  - **Container Port:** 3000 → **Service Port:** 80
  - **Service Type:** ClusterIP
  - **ServiceAccount:** `aed-frontend-sa`
- **Ingress Routing:**  
  - Host: `""` (wildcard)  
  - Path: `/`  
  - Backend: `aed-frontend:80`
- **Traffic:**  
  - Receives from: `ingress-nginx`
  - Calls: `aed-backend.backend.svc.cluster.local:80` (internal)

---

### **Backend**
- **Namespace:** `backend`
- **Deployment:** `aed-backend`
  - **Replicas:** 2 (min) → 10 (max, HPA)
  - **Image:** `acrsharedinc001/aed-backend`
  - **Container Port:** 5000 → **Service Port:** 80
  - **Service Type:** ClusterIP
  - **ServiceAccount:** `backend-sa` (Workload Identity)
- **Traffic:**  
  - Receives from: `frontend` namespace, `ingress-nginx` namespace, same namespace pods
  - Calls: Azure SQL Server (private endpoint, VNet)

---

### **
Database**
- **Azure SQL Server**
  - **Access:** Private endpoint, VNet only

---

## **Traffic Flow**
```
Internet
   │
   ▼
LoadBalancer IP (ingress-nginx-controller)
   │
   ▼
ingress-nginx (namespace)
   │
   ▼
frontend pod (aed-frontend)
   │
   ▼
backend pod (aed-backend)
   │
   ▼
Azure SQL Server (private endpoint)
```

---

## **Autoscaling (HPA)**
| Workload  | Min Replicas | Max Replicas | CPU Trigger | Memory Trigger |
|-----------|--------------|--------------|-------------|---------------|
| Frontend  | 2            | 10           | 70%         | 80%           |
| Backend   | 2            | 10           | 70%         | 80%           |

---

## **Network Policies**
- **Backend** allows inbound only from:
  - `frontend` namespace (pod → pod)
  - `ingress-nginx` namespace
  - Same namespace pods
- **Frontend** allows inbound only from:
  - `ingress-nginx` namespace
- **All other traffic is denied by default.**

---

## **Workload Identity (Backend Only)**
- **ServiceAccount:** `backend-sa`
- **Azure Managed Identity:** `id-aks-prod-public-backend-workload`
  - **Key Vault Secrets User:** `aed-prod-key-vault-001`
  - **Key Vault Reader:** `aed-prod-key-vault-001`
- **App Authentication:** Uses `DefaultAzureCredential()` to fetch `sql-admin-username` & `sql-admin-password`

---

## **Resource Sizing**
| Workload | CPU Request | CPU Limit | Memory Request | Memory Limit |
|----------|-------------|-----------|---------------|-------------|
| Backend  | 200m        | 500m      | 256Mi         | 512Mi       |
| Frontend | 100m        | 250m      | 128Mi         | 256Mi       |

---

## **Security**
- Pods run as non-root (`runAsUser: 1000`)
- `allowPrivilegeEscalation: false`
- All capabilities dropped (`drop: ALL`)
- `seccompProfile: RuntimeDefault`
- Network policies enforce namespace isolation

---
