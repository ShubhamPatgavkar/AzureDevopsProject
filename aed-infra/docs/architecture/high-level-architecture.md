# High-Level Architecture

## System Overview

The AED platform is a cloud-native application running on Microsoft Azure. The infrastructure is fully managed via Terraform and deployed through Azure DevOps pipelines. Three isolated environments exist — **dev**, **qa**, and **prod** — each with independent resource groups, networking, and state files.

The most significant architectural distinction between environments is the **compute layer**:

| Environment | Compute | Region | Purpose |
|---|---|---|---|
| dev | Azure App Service (P1v3) | North Europe | Developer iteration |
| qa | Azure App Service (P1v3) | North Europe | Pre-release validation |
| prod | Azure Kubernetes Service (Standard tier) | Central India | Production workloads |

This design deliberately uses the simplest compute tier that works at each stage, reserving AKS for production where orchestration, autoscaling, and workload isolation are needed.

---

## Architecture Diagram

```mermaid
graph TB
    subgraph SharedInfra["Shared Infrastructure — rg-aedp-shared-inc-001"]
        ACR["Azure Container Registry<br/>acrsharedinc001.azurecr.io"]
        KV["Azure Key Vault<br/>aed-prod-key-vault"]
        STATE["Terraform State<br/>staedptfstateinc001 / tfstate"]
    end

    subgraph DevEnv["Dev Environment — North Europe"]
        DEV_RG["Resource Group<br/>rg-aedp-dev-aedp-002"]
        DEV_APP["App Service Plan P1v3<br/>Frontend + Backend Web Apps"]
        DEV_SQL["Azure SQL S1<br/>Private Endpoint"]
        DEV_NET["VNet 10.0.0.0/16"]
    end

    subgraph QAEnv["QA Environment — North Europe"]
        QA_RG["Resource Group<br/>rg-aedp-qa-*"]
        QA_APP["App Service Plan P1v3<br/>Frontend + Backend Web Apps"]
        QA_SQL["Azure SQL S1<br/>Private Endpoint"]
        QA_NET["VNet 10.1.0.0/16"]
    end

    subgraph ProdEnv["Prod Environment — Central India"]
        PROD_RG["Resource Group<br/>rg-prod-infra"]
        PROD_AKS["AKS Standard Tier<br/>aks-prod-public<br/>Kubernetes v1.35.4"]
        PROD_SQL["Azure SQL<br/>Private Endpoint only"]
        PROD_NET["VNet 10.30.0.0/16"]
        PROD_MON["Monitoring Stack<br/>Log Analytics + App Insights<br/>Container Insights"]
    end

    subgraph ADO["Azure DevOps"]
        PIPE_DEV["dev-infra-pipeline"]
        PIPE_QA["qa-pipeline"]
        PIPE_PROD["prod-infra-pipeline"]
    end

    ACR --> DEV_APP
    ACR --> QA_APP
    ACR --> PROD_AKS
    KV --> DEV_APP
    KV --> PROD_AKS
    PIPE_DEV -->|terraform apply| DEV_RG
    PIPE_QA -->|terraform apply| QA_RG
    PIPE_PROD -->|terraform apply| PROD_RG
```

---

## Core Components

### Shared Infrastructure

Shared resources live in a **single resource group** (`rg-aedp-shared-inc-001`) and are referenced by all environments as **data sources** (not managed by per-environment Terraform). This avoids recreating expensive or singleton resources per environment.

| Resource | Name | Managed by |
|---|---|---|
| Azure Container Registry | `acrsharedinc001` | Shared Terraform / manual |
| Azure Key Vault | `aed-prod-key-vault` | Shared / pre-existing |
| Terraform state storage | `staedptfstateinc001` | Pre-provisioned (bootstrap) |

### Application Layer

**Dev/QA:** Frontend and backend applications run as Linux Web Apps on Azure App Service. They pull Docker images from ACR. VNet integration puts the apps inside a dedicated VNet with private access to SQL.

**Prod:** Both applications are containerised and deployed to AKS. The backend uses OIDC Workload Identity to authenticate to Key Vault — no service principal credentials are stored in pods.

### Data Layer

Azure SQL Server v12.0 with a single database is used in all environments. All SQL servers are configured with:
- No public network access
- Private endpoint in the `snet-private-endpoint` subnet
- TLS 1.2 minimum
- Auto-generated admin password stored in Key Vault

### Observability

Azure Monitor is the observability platform:
- **Log Analytics Workspace** — central log sink for all resources
- **Application Insights** — request telemetry, exceptions, dependencies
- **Container Insights** — pod/node-level metrics in prod (AKS)
- **Metric Alerts** — CPU, memory, SQL storage, App Service 5xx errors
- **Workbook** — unified dashboard

---

## Network Isolation Model

Each environment has its own VNet. There is no VNet peering between environments — isolation is complete. The shared ACR and Key Vault are accessed:
- From App Service: over VNet-integrated service endpoints
- From AKS: over the pod network via private endpoints and private DNS

See [network-architecture.md](network-architecture.md) for full VNet and subnet layouts.

---

## Security Controls

| Layer | Control |
|---|---|
| Identity | OIDC Workload Identity (AKS → Key Vault), SPN with RBAC for pipelines |
| Network | Private endpoints for SQL and Key Vault, NSGs on all subnets |
| IaC scanning | Checkov (CIS/NIST/SOC2) + tfsec in every pipeline run |
| Cost visibility | Infracost in INR on every plan |
| Runtime | Microsoft Defender for Cloud, Azure Policy |

See [../security/](../security/) for details.
