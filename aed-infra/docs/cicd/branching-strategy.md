# Branching Strategy

## Branch to Environment Mapping

| Branch | Triggers pipeline | Deploys to |
|---|---|---|
| `dev` | `dev-infra-pipeline.yml` | dev environment |
| `dev/qa` | `qa-pipeline.yml` | qa environment |
| `feature/prod/infra` | `prod-infra-pipeline.yml` | prod environment (with approval gate) |
| `main` / any other | No automatic trigger | — |

---

## Branch Flow

```mermaid
gitGraph
    commit id: "Initial commit"
    branch dev
    checkout dev
    commit id: "Add networking module"
    commit id: "Add SQL module"
    branch dev/qa
    checkout dev/qa
    merge dev id: "Promote dev → QA"
    checkout dev
    commit id: "Fix NSG rules"
    commit id: "Add monitoring alerts"
    branch feature/prod/infra
    checkout feature/prod/infra
    merge dev/qa id: "Promote QA → Prod PR"
    commit id: "Prod-specific tuning"
```

---

## Branch Descriptions

### `dev`

- The primary working branch
- All infrastructure changes start here
- Pipeline triggers automatically on every push
- `softFail: true` on security scan — experimental changes allowed
- No approval gate on apply — fast feedback loop

### `dev/qa`

- Receives merges from `dev` when dev testing passes
- Mirrors dev pipeline but targets qa resources
- A merge to `dev/qa` signals "ready for QA validation"

### `feature/prod/infra`

- Receives merges from `dev/qa` (or directly for prod-only changes)
- Requires **manual approval** in the Azure DevOps `prod` environment before apply
- Changes here must have passed dev and QA validation

### Feature branches

- Developers create short-lived branches off `dev` for individual changes: `feature/add-redis`, `fix/nsg-rule`
- Merged back to `dev` via pull request
- No pipeline trigger on feature branches (prevent accidental applies)

---

## Pull Request Process

| PR | From | To | Reviewer requirement |
|---|---|---|---|
| Feature → Dev | `feature/*` | `dev` | 1 reviewer |
| Dev → QA | `dev` | `dev/qa` | 1 reviewer + dev environment verified |
| QA → Prod | `dev/qa` | `feature/prod/infra` | 2 reviewers + QA sign-off |

---

## Branch Protection Rules (Recommended)

Configure in Azure DevOps repository settings:

| Branch | Required checks | Delete on merge |
|---|---|---|
| `dev` | Pipeline must pass | No |
| `dev/qa` | Pipeline must pass | No |
| `feature/prod/infra` | Pipeline must pass + 2 approvals | No |

---

## Hotfix Process

For urgent prod fixes that cannot wait for the full dev → qa → prod promotion:

1. Create branch `hotfix/issue-description` off `feature/prod/infra`
2. Make minimal targeted fix
3. Open PR directly to `feature/prod/infra` with hotfix label
4. Get emergency review approval
5. Pipeline runs — prod apply requires ADO environment approval
6. After prod is fixed, backport the change to `dev` and `dev/qa`
