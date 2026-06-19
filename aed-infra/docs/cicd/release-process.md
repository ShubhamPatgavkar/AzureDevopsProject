# Release Process

## What Counts as a Release

In this infrastructure repo, a **release** is a successful `terraform apply` to an environment. There are no versioned releases or tags — the state of the infrastructure at any point is defined by the Terraform code in the branch that last triggered the pipeline.

---

## Standard Release Flow

### Step 1 — Dev Apply (automatic)

```bash
# Push infrastructure change to dev branch
git checkout dev
git add .
git commit -m "feat: add Redis cache module"
git push origin dev
```

The `dev-infra-pipeline` triggers automatically. Stages run sequentially:
1. **FormatValidate** — must pass
2. **SecurityScan** — advisory findings published
3. **Plan** — review the plan in the pipeline log
4. **Apply** — runs automatically (no approval gate)

**Verify:** Check the Azure portal that resources were created/updated as expected.

### Step 2 — QA Apply (automatic)

After dev is validated:

```bash
git checkout dev/qa
git merge dev
git push origin dev/qa
```

The `qa-pipeline` triggers. Same stage flow as dev.

**Verify:** Run any integration tests or manual checks against QA environment.

### Step 3 — Prod Apply (manual approval required)

After QA sign-off:

```bash
git checkout feature/prod/infra
git merge dev/qa
git push origin feature/prod/infra
```

The `prod-infra-pipeline` triggers:
1. **FormatValidate** — must pass
2. **SecurityScan** — review findings before approving
3. **Plan** — a team member must review the plan output carefully
4. **[Manual approval]** — approver reviews the plan and approves in Azure DevOps
5. **Apply** — runs after approval
6. **StoreOutputs** — writes Terraform outputs to `prod-aks-config` variable group

---

## Pre-Apply Checklist (Prod)

Before approving the prod apply gate:

- [ ] Plan shows only the expected changes (no unexpected destroys)
- [ ] Security scan findings reviewed — no unacknowledged CRITICAL findings
- [ ] Infracost report shows acceptable cost delta
- [ ] Change was validated in dev and QA
- [ ] Deployment timing is within the maintenance window if possible (off-peak hours)
- [ ] On-call engineer is aware and monitoring

---

## Post-Apply Verification

After prod apply completes:

```bash
# Get fresh kubeconfig
az aks get-credentials \
  --name aks-prod-public \
  --resource-group rg-prod-infra \
  --overwrite-existing

# Verify nodes are healthy
kubectl get nodes -o wide

# Verify pods are running
kubectl get pods -A

# Verify SQL connectivity (from within the VNet / a pod)
kubectl exec -it <test-pod> -n backend -- \
  nslookup my-prod-sql-server.database.windows.net
```

Check Azure Monitor for any alert firing within 15 minutes of the apply.

---

## Release Artefacts

Every pipeline run produces downloadable artifacts:

| Artifact | Source | Content |
|---|---|---|
| `checkov-report` | SecurityScan stage | JUnit XML of all Checkov findings |
| `tfsec-report` | SecurityScan stage | JUnit XML of all tfsec findings |
| `infracost-report` | SecurityScan stage | HTML cost breakdown |
| `terraform-plan` | Plan stage | Binary plan file (used by Apply stage) |

Artifacts are retained for the ADO default retention period (typically 30 days). Download them from the pipeline run summary page.

---

## Emergency Release

For urgent production fixes outside normal working hours:

1. The approver for the ADO `prod` environment can approve from the Azure DevOps mobile app or web
2. The pipeline runs immediately after approval
3. Post-incident: document what changed and why in the next standup
