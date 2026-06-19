# Infrastructure Repository — Branching Strategy & Guidelines

| | |
|---|---|
| **Repository** | `aed-infra` |
| **Version** | 2.0 |
| **Owner** | AzureOps |
| **Last Updated** | 12-5-2026 |

---

## Table of Contents

1. [Branch Structure](#branch-structure)
2. [Branch Protection Rules](#branch-protection-rules)
3. [Branch Naming Conventions](#branch-naming-conventions)
4. [Commit Message Format](#commit-message-format)
5. [Commit Message Template Setup](#commit-message-template-setup)
6. [Pre-Commit Requirements](#pre-commit-requirements)
7. [Workflows](#workflows)
8. [Release & Tagging](#release--tagging)
9. [Branch Cleanup Policy](#branch-cleanup-policy)
10. [Rollback Procedures](#rollback-procedures)

---

## Branch Structure

The repository follows a **three-tier branching model** — changes flow upward from feature branches through `dev` and `qa` before reaching `prod`.

```
feature/* ──┐
bugfix/*  ──┼──► dev ──► qa ──► prod
            │
hotfix/*  ──┴──────────────────► prod (emergency path)
                                   │
                                   └──► backmerge to dev & qa
```

| Branch | Purpose | Deploys To |
|--------|---------|------------|
| `feature/*` | New features and enhancements | — |
| `bugfix/*` | Bug fixes | — |
| `hotfix/*` | Critical production patches | — |
| `dev` | Integration testing | Development environment |
| `qa` | Quality assurance & UAT | QA / Staging environment |
| `prod` | Live production code | Production environment |

---

## Branch Protection Rules

No direct pushes are allowed to `dev`, `qa`, or `prod`. All changes must go through a Pull Request.

| Rule | `dev` | `qa` | `prod` |
|---|:---:|:---:|:---:|
| Direct push allowed | ❌ | ❌ | ❌ |
| Minimum reviewers | 1 | 2 | 2 |
| Creator can approve own PR | ✅ | ❌ | ❌ |
| Work item required | Optional | ✅ | ✅ |
| All comments must be resolved | ✅ | ✅ | ✅ |
| Build validation required | ✅ | ✅ | ✅ |
| Auto-included reviewers | None | None | Tech Lead |
| Votes reset on new push | ✅ | ✅ | ✅ |

---

## Branch Naming Conventions

| Type | Pattern | Example |
|------|---------|---------|
| Feature | `feature/<description>` | `feature/add-aks-cluster` |
| Bug Fix | `bugfix/<issue-id>-<description>` | `bugfix/123-fix-nsg-rules` |
| Hotfix | `hotfix/<description>` | `hotfix/critical-security-patch` |
| Release | `release/<version>` | `release/v1.2.0` |

---

## Commit Message Format

```
<type>(<scope>): <short description>   ← 72 chars max

[optional body — WHAT changed]

[optional footer — WHY / ticket: AB#<id>]
```

**Rules:**
- Subject line: imperative mood, no trailing period, ≤ 72 characters
- Reference ADO work items with `AB#<id>` in the footer — this auto-links the commit in Azure DevOps
- For merge commits, list the related PRs: `Merged PR #<id>`

**Allowed types:**

| Type | When to use |
|------|------------|
| `feat` | New feature |
| `fix` | Bug fix |
| `docs` | Documentation changes |
| `refactor` | Code restructuring (no behaviour change) |
| `test` | Adding or updating tests |
| `chore` | Maintenance / tooling tasks |
| `security` | Security-related changes |

**Allowed scopes:**

| Scope | Area |
|-------|------|
| `networking` | VNets, NSGs, peering, DNS |
| `compute` | VMs, scale sets |
| `storage` | Storage accounts, blobs |
| `iam` | Roles, policies, identities |
| `aks` | Kubernetes cluster resources |
| `acr` | Azure Container Registry |
| `sql` | Azure SQL, Cosmos, PostgreSQL |
| `monitoring` | Log Analytics, alerts, dashboards |
| `security` | Defender, policies, compliance |
| `webapp` | App Services, Functions |
| `rg` | Resource groups |
| `pipeline` | CI/CD pipeline definitions |

**Examples:**

```
feat(aks): add node pool autoscaling configuration
AB#1042

fix(networking): correct subnet address space overlap

security(iam): restrict storage account public access
AB#987
```

---

## Commit Message Template Setup

> **Action required for every developer.** Run this once after cloning the repo.

A `.gitmessage` file at the repo root pre-fills the commit editor with the correct format, types, and scopes.

```bash
# Run from the repo root
git config commit.template .gitmessage
```

Verify:

```bash
git config --get commit.template
# Expected: .gitmessage
```

> The template is only shown when you run `git commit` (no `-m` flag). Comment lines (`#`) are stripped from the saved message.

---

## Pre-Commit Requirements

Before pushing changes, ensure the following checks pass locally:

### Terraform Formatting

```bash
# Check formatting (fails if files need formatting)
terraform fmt -check -recursive

# Auto-format all files
terraform fmt -recursive
```

### Terraform Validation

```bash
# Validate configuration syntax
cd environments/<env>
terraform init -backend=false
terraform validate
```

### Security Scanning

The pipeline runs **Checkov** and **tfsec** automatically. Run locally to catch issues early:

```bash
# Checkov scan
checkov -d . --framework terraform

# tfsec scan
tfsec .
```

> **Note:** PRs will fail if security scans detect high-severity findings.

---

## Workflows

### 1. Feature / Bugfix → `dev`

```bash
# Start from dev
git checkout dev
git pull origin dev

# Create your branch
git checkout -b feature/add-vnet-peering

# Make changes, format, and validate
terraform fmt -recursive
terraform validate

# Commit and push
git add .
git commit -m "feat(networking): add VNet peering configuration"
git push origin feature/add-vnet-peering
```

Open a PR targeting `dev`.

---

### 2. Promote `dev` → `qa`

After successful integration testing in dev:

```bash
git checkout qa
git pull origin qa

# Create PR from dev to qa (via Azure DevOps UI)
# Or merge locally if permitted:
git merge origin/dev
git push origin qa
```

Open a PR: `dev` → `qa`. Requires 2 reviewers and linked work item.

---

### 3. Promote `qa` → `prod`

After UAT sign-off:

```bash
git checkout prod
git pull origin prod
```

Open a PR: `qa` → `prod`. Requires:
- 2 reviewers (Tech Lead auto-included)
- Linked work item
- All security scans passing

---

### 4. Hotfix → `prod` (Emergency Path)

For critical production issues that cannot wait for the normal flow:

```bash
# Create hotfix branch from prod
git checkout prod
git pull origin prod
git checkout -b hotfix/critical-security-patch

# Apply fix
git add .
git commit -m "security(iam): patch critical vulnerability"
git push origin hotfix/critical-security-patch
```

1. Open PR: `hotfix/*` → `prod` (expedited review)
2. After merge, **backmerge to `qa` and `dev`**:

```bash
# Backmerge to qa
git checkout qa
git pull origin qa
git merge origin/prod
git push origin qa

# Backmerge to dev
git checkout dev
git pull origin dev
git merge origin/prod
git push origin dev
```

> **Important:** Always backmerge hotfixes to prevent regression in future releases.

---

## Release & Tagging

### Versioning Strategy

Follow **Semantic Versioning** (`MAJOR.MINOR.PATCH`):

| Change Type | Version Bump | Example |
|-------------|--------------|---------|
| Breaking infrastructure changes | MAJOR | `v1.0.0` → `v2.0.0` |
| New features, modules | MINOR | `v1.0.0` → `v1.1.0` |
| Bug fixes, patches | PATCH | `v1.0.0` → `v1.0.1` |

### Creating a Release Tag

After merging to `prod`:

```bash
git checkout prod
git pull origin prod

# Create annotated tag
git tag -a v1.2.0 -m "Release v1.2.0: Add AKS monitoring and ACR integration"

# Push tag
git push origin v1.2.0
```

### Tag Naming Convention

| Pattern | Example | Use Case |
|---------|---------|----------|
| `v<major>.<minor>.<patch>` | `v1.2.0` | Production releases |
| `v<major>.<minor>.<patch>-rc.<n>` | `v1.2.0-rc.1` | Release candidates |

---

## Branch Cleanup Policy

| Branch Type | Retention | Action |
|-------------|-----------|--------|
| `feature/*` | 7 days after merge | Auto-delete |
| `bugfix/*` | 7 days after merge | Auto-delete |
| `hotfix/*` | 14 days after merge | Auto-delete |
| `release/*` | 30 days after merge | Manual review |
| `dev`, `qa`, `prod` | Permanent | Protected |

### Manual Cleanup

```bash
# Delete local branch
git branch -d feature/completed-feature

# Delete remote branch
git push origin --delete feature/completed-feature
```

> **Tip:** Enable "Delete source branch after merge" in Azure DevOps PR settings.

---

## Rollback Procedures

### Option 1: Revert Commit (Preferred)

Creates a new commit that undoes changes — preserves history.

```bash
git checkout prod
git pull origin prod

# Revert the problematic commit
git revert <commit-sha>
git push origin prod
```

### Option 2: Reset to Previous Tag

For severe issues, reset to a known good state:

```bash
# Identify last good release
git tag -l

# Reset prod to previous tag (requires force push — use with caution)
git checkout prod
git reset --hard v1.1.0
git push origin prod --force
```

> **Warning:** Force push rewrites history. Coordinate with the team before using.

### Option 3: Terraform State Rollback

If infrastructure state is corrupted:

```bash
# List state history (if using Azure Storage backend with versioning)
az storage blob list --container-name tfstate --account-name <storage-account> --query "[].{name:name, snapshot:snapshot}"

# Restore previous state version via Azure Portal or CLI
```

> **Best Practice:** Always run `terraform plan` before `terraform apply` to review changes.