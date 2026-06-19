# Network Architecture

## Overview

Each environment has a fully isolated Virtual Network. There is no peering between dev, qa, and prod — traffic cannot flow between them. Shared resources (ACR, Key Vault) are accessed via service endpoints or private endpoints within each environment's VNet.

---

## Dev / QA Network (North Europe)

```mermaid
graph TB
    subgraph VNet["VNet: vnet-webapp-dev-001 — 10.0.0.0/16 (dev) | 10.1.0.0/16 (qa)"]
        subgraph SNET_FE["snet-frontend — 10.0.1.0/24"]
            FE["App Service Plan<br/>Frontend Web App<br/>VNet Integration"]
        end
        subgraph SNET_BE["snet-backend — 10.0.2.0/24"]
            BE["App Service Plan<br/>Backend Web App<br/>VNet Integration"]
        end
        subgraph SNET_PE["snet-private-endpoint — 10.0.3.0/24"]
            PE_SQL["Private Endpoint<br/>→ Azure SQL"]
        end
    end

    NSG_FE["NSG: Allow 80, 443 inbound<br/>Subnet delegation: Microsoft.Web/serverFarms"] --> SNET_FE
    NSG_BE["NSG: Allow App Service inbound<br/>Subnet delegation: Microsoft.Web/serverFarms"] --> SNET_BE
    BE --> PE_SQL
    PE_SQL --> SQL["Azure SQL Server<br/>No public access"]
    SNET_FE --> DNS_FE["Private DNS Zone<br/>privatelink.database.windows.net"]
```

### Subnet Layout — Dev

| Subnet | CIDR | Purpose | Delegation |
|---|---|---|---|
| `snet-frontend` | `10.0.1.0/24` | Frontend App Service VNet integration | `Microsoft.Web/serverFarms` |
| `snet-backend` | `10.0.2.0/24` | Backend App Service VNet integration | `Microsoft.Web/serverFarms` |
| `snet-private-endpoint` | `10.0.3.0/24` | Private endpoints for SQL | None |

---

## Prod Network (Central India)

```mermaid
graph TB
    subgraph VNet["VNet — 10.30.0.0/16"]
        subgraph SNET_AKS["snet-aks-nodes — 10.30.2.0/24"]
            SYS["System Node Pool<br/>Standard_B2s_v2 × 2"]
            APP["App Node Pool<br/>Standard_B2s_v2 × 2"]
        end
        subgraph SNET_PE["snet-private-endpoints — 10.30.4.0/24"]
            PE_SQL["Private Endpoint<br/>→ Azure SQL"]
        end
    end

    NSG_AKS["NSG — AKS subnet"] --> SNET_AKS
    NSG_PE["NSG — PE subnet"] --> SNET_PE
    APP --> PE_SQL
    PE_SQL --> SQL["Azure SQL Server<br/>my-prod-sql-server<br/>No public access"]
    DNS["Private DNS Zone<br/>privatelink.database.windows.net"] --> PE_SQL
    VNet --> ACR["ACR<br/>acrsharedinc001<br/>(shared, via AcrPull role)"]
```

### Subnet Layout — Prod

| Subnet | CIDR | Purpose |
|---|---|---|
| `snet-aks-nodes` | `10.30.2.0/24` | AKS node VMs (system + app pools) |
| `snet-private-endpoints` | `10.30.4.0/24` | Private endpoints for SQL and Key Vault |

---

## Network Security Groups

NSGs are provisioned by the `modules/network-security-group` module and attached at the subnet level.

### Dev/QA NSG Rules (snet-frontend)

| Priority | Direction | Protocol | Port | Source | Action |
|---|---|---|---|---|---|
| 100 | Inbound | TCP | 80 | Any | Allow |
| 100 | Inbound | TCP | 443 | Any | Allow |
| 65000 | Inbound | Any | Any | VirtualNetwork | Allow |
| 65001 | Inbound | Any | Any | AzureLoadBalancer | Allow |
| 65500 | Inbound | Any | Any | Any | Deny |

### NSG Design Principles

- **Default deny** — all traffic not explicitly allowed is blocked
- **No `0.0.0.0/0` inbound** to backend or private endpoint subnets
- **VirtualNetwork service tag** allows internal VNet traffic for App Service ↔ SQL

---

## Private Endpoints and DNS

Private endpoints replace public endpoints for Azure PaaS services. When a private endpoint is created:

1. A private IP address (from `snet-private-endpoint`) is assigned to the service
2. A DNS A-record is written to the private DNS zone (e.g. `privatelink.database.windows.net`)
3. The DNS zone is linked to the environment's VNet

This means any resource inside the VNet that queries `my-prod-sql-server.database.windows.net` receives the **private IP** (`10.30.4.x`), not the public IP. The SQL server has `public_network_access_enabled = false` so the public endpoint is not reachable at all.

**Managed by:**
- `modules/private-endpoint` — creates the endpoint and NIC
- `modules/private-dns` — creates the zone and VNet link

---

## DNS Resolution Chain

```
Pod queries: my-prod-sql-server.database.windows.net
        ↓
AKS CoreDNS → Azure DNS (168.63.129.16)
        ↓
Azure DNS checks: is there a private DNS zone link for this VNet?
        ↓  YES
Returns: 10.30.4.x (private endpoint IP)
        ↓
Connection routed inside VNet — never leaves Azure backbone
```

If the VNet link is missing, Azure DNS returns the public IP, and the connection fails because public access is disabled. See [../operations/runbooks/sql-unreachable.md](../operations/runbooks/sql-unreachable.md).

---

## AKS Network Configuration

| Setting | Value |
|---|---|
| Network plugin | Azure CNI |
| Network plugin mode | Overlay |
| Network policy | Calico |
| Pod CIDR | `192.168.0.0/16` |
| Service CIDR | `172.16.0.0/16` |
| DNS service IP | `172.16.0.10` |
| Load balancer | Standard SKU |
| Outbound type | `loadBalancer` (managed outbound IPs) |

**Azure CNI Overlay** means pods get IPs from the pod CIDR (`192.168.0.0/16`) rather than from the VNet subnet. This allows far more pods per node than native Azure CNI while still keeping pods inside a controlled network. **Calico** enforces NetworkPolicy resources between pods.
