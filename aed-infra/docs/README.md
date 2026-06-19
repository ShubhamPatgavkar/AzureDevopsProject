# AED Infrastructure Documentation

Infrastructure-as-code for the AED platform. Terraform-managed Azure infrastructure deployed via Azure DevOps pipelines across three environments (dev, QA, prod).

---

## Quick Links

| I want to... | Go to |
|---|---|
| Understand the system architecture | [architecture/high-level-architecture.md](architecture/high-level-architecture.md) |
| Get my local machine set up | [onboarding/local-setup.md](onboarding/local-setup.md) |
| Set up Azure DevOps from scratch | [how-to-guides/setup-azure-devops.md](how-to-guides/setup-azure-devops.md) |
| Understand how pipelines work | [cicd/pipeline-overview.md](cicd/pipeline-overview.md) |
| Respond to a production incident | [operations/sre/incident-management.md](operations/sre/incident-management.md) |
| Debug a specific problem | [operations/runbooks/](operations/runbooks/) |
| Understand security controls | [security/](security/) |

---

## Documentation Structure

```
docs/
├── architecture/          System design and component diagrams
├── infrastructure/        Terraform and Azure resource details
│   ├── terraform/         Module system, state, naming conventions
│   ├── azure/             Per-service setup (AKS, SQL, Key Vault, etc.)
│   └── kubernetes/        AKS-specific configuration
├── cicd/                  Pipelines, branching, release process
├── operations/            Day-to-day operations
│   ├── runbooks/          Step-by-step incident response
│   ├── monitoring/        Alerts and logging
│   └── sre/               SLOs, incident management, postmortems
├── security/              Security controls, RBAC, scanning, compliance
├── environments/          Per-environment configuration reference
├── onboarding/            Getting started for new team members
└── how-to-guides/         Task-oriented guides
```

---

## Architecture

| Document | Description |
|---|---|
| [High-Level Architecture](architecture/high-level-architecture.md) | System overview, component breakdown, security controls |
| [Network Architecture](architecture/network-architecture.md) | VNets, subnets, NSGs, private endpoints, DNS |
| [Kubernetes Architecture](architecture/kubernetes-architecture.md) | AKS cluster, node pools, RBAC, OIDC, add-ons |
| [Database Design](architecture/database-design.md) | SQL Server setup, access model, private connectivity |

---

## Infrastructure

### Terraform

| Document | Description |
|---|---|
| [Terraform Structure](infrastructure/terraform/terraform-structure.md) | Repo layout, module system, provider config |
| [Remote State](infrastructure/terraform/remote-state.md) | State backend, locking, backups, bootstrap |
| [Naming Conventions](infrastructure/terraform/naming-conventions.md) | Resource naming patterns, prefixes, tags |
| [Environment Strategy](infrastructure/terraform/environment-strategy.md) | Three-environment model, shared resources |
| [Module Usage](infrastructure/terraform/module-usage.md) | Using and creating modules, 13-module catalogue |

### Azure Services

| Document | Description |
|---|---|
| [AKS Setup](infrastructure/azure/aks-setup.md) | Cluster config, node pools, credentials, outputs |
| [ACR Setup](infrastructure/azure/acr-setup.md) | Shared registry, image naming, AKS pull access |
| [Networking](infrastructure/azure/networking.md) | VNet, subnets, NSGs, private endpoints, App Service VNet integration |
| [Key Vault](infrastructure/azure/keyvault.md) | Secrets stored, access model, password lifecycle |
| [Managed Identity](infrastructure/azure/managed-identity.md) | OIDC Workload Identity chain, ADO WIF |

### Kubernetes

| Document | Description |
|---|---|
| [Autoscaling](infrastructure/kubernetes/autoscaling.md) | VMSS autoscaling, HPA, cluster autoscaler config |

---

## CI/CD

| Document | Description |
|---|---|
| [Pipeline Overview](cicd/pipeline-overview.md) | 5 pipelines, stages, template architecture |
| [Branching Strategy](cicd/branching-strategy.md) | Branch to environment mapping, PR process |
| [Release Process](cicd/release-process.md) | Dev to QA to prod promotion, pre-apply checklist |
| [Rollback Process](cicd/rollback-process.md) | Three rollback options, decision flowchart |
| [Azure DevOps Pipelines](cicd/azure-devops-pipelines.md) | Service connections, variable groups, ADO environments |
| [Artifact Management](cicd/artifact-management.md) | Checkov/tfsec reports, plan artifacts, retention |

---

## Operations

### Runbooks

| Document | Scenario |
|---|---|
| [Pod CrashLoopBackOff](operations/runbooks/pod-crashloop.md) | AKS pod won't start |
| [Node Not Ready](operations/runbooks/node-not-ready.md) | AKS node unhealthy |
| [High CPU / Memory](operations/runbooks/high-cpu-memory.md) | AKS or SQL resource pressure |
| [State Lock](operations/runbooks/state-lock.md) | Terraform state lock stuck |
| [SQL Unreachable](operations/runbooks/sql-unreachable.md) | Database connectivity failure |

### Monitoring

| Document | Description |
|---|---|
| [Alerts](operations/monitoring/alerts.md) | Full alert inventory, thresholds, action groups |
| [Logging](operations/monitoring/logging.md) | Log Analytics, diagnostic settings, KQL queries |

### SRE

| Document | Description |
|---|---|
| [SLA / SLO / SLI](operations/sre/sla-slo-sli.md) | Reliability targets and error budgets |
| [Incident Management](operations/sre/incident-management.md) | Severity levels, response process |
| [Postmortem Template](operations/sre/postmortem-template.md) | Blameless postmortem template |

---

## Security

| Document | Description |
|---|---|
| [Secrets Management](security/secrets-management.md) | Key Vault, password lifecycle, no plaintext secrets |
| [RBAC](security/rbac.md) | Azure RBAC, Kubernetes RBAC, least privilege |
| [Vulnerability Scanning](security/vulnerability-scanning.md) | Checkov, tfsec, how to read and suppress findings |
| [Compliance](security/compliance.md) | CIS/NIST/SOC2 benchmarks, Defender for Cloud, known gaps |
| [Policy Enforcement](security/policy-enforcement.md) | Pipeline enforcement, Azure Policy (planned), Defender |

---

## Environments

| Document | Description |
|---|---|
| [Dev](environments/dev.md) | North Europe, App Service P1v3, VNet 10.0.0.0/16 |
| [QA](environments/qa.md) | North Europe, App Service P1v3, VNet 10.1.0.0/16 |
| [Prod](environments/prod.md) | Central India, AKS Standard, full monitoring |

---

## Onboarding

| Document | Description |
|---|---|
| [Local Setup](onboarding/local-setup.md) | Prerequisites, authenticate, terraform init |
| [Access Request](onboarding/access-request.md) | What access you need and how to request it |
| [Developer Guide](onboarding/developer-guide.md) | Day-to-day workflow, conventions, PR checklist |
| [Troubleshooting](onboarding/troubleshooting.md) | Common onboarding issues |

---

## How-To Guides

| Document | Description |
|---|---|
| [Setup Azure DevOps](how-to-guides/setup-azure-devops.md) | Full ADO setup from scratch |
| [Add New Environment](how-to-guides/add-new-environment.md) | 8-step guide with checklist |
| [Add New Module](how-to-guides/add-new-module.md) | 8-step guide with Redis example |
| [Run Destroy Pipeline](how-to-guides/run-destroy-pipeline.md) | Controlled infrastructure teardown |
| [Incident Runbook](how-to-guides/incident-runbook.md) | 12-scenario comprehensive runbook |
| [Troubleshooting](how-to-guides/troubleshooting.md) | Quick-lookup diagnostic tables |

---

## Technology Stack

| Component | Technology | Version |
|---|---|---|
| Infrastructure-as-Code | Terraform | 1.9.5 |
| Cloud platform | Microsoft Azure | — |
| Prod compute | AKS (Standard tier) | Kubernetes 1.35.4 |
| Dev/QA compute | Azure App Service | P1v3 |
| CI/CD | Azure DevOps Pipelines | — |
| IaC security scanning | Checkov | 3.2.255 |
| IaC security scanning | tfsec | 1.28.6 |
| Cost estimation | Infracost | 0.10.35 |
| Container registry | Azure Container Registry | Standard |
| Secrets | Azure Key Vault | — |
| Observability | Azure Monitor + Log Analytics + App Insights | — |
