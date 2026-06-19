# PR → `dev`
<!-- Replace <target-branch> with: dev, qa, or prod -->
 
## What changed
<!-- One or two sentences. What does this PR do and why. -->
 
## Type of Change
- [ ] New resource/module
- [ ] Resource modification
- [ ] Resource deletion
- [ ] Configuration update
- [ ] Bug fix
- [ ] Documentation only

## Affected Components
**Environment(s):** <!-- dev / qa / prod -->  
**Module(s):** <!-- e.g., aks, networking, sql, webapp -->  
**Resources:** <!-- List key resources affected -->

## Linked Work Item
AB#
 
---
 
## Pre-Merge Checklist

### Code Quality
- [ ] `terraform fmt` applied to all modified files
- [ ] `terraform validate` passes locally
- [ ] No hardcoded values — variables and locals used where appropriate
- [ ] Variable names follow naming conventions
- [ ] Outputs defined for values needed by other modules

### Security & Compliance
- [ ] No secrets committed — sensitive values sourced from Key Vault or pipeline variables
- [ ] `tfsec` passes — no new HIGH/CRITICAL findings
- [ ] `checkov` passes — no new HIGH/CRITICAL findings
- [ ] NSG rules reviewed and justified (if applicable)
- [ ] Private endpoints used where required (SQL, Storage, etc.)
- [ ] RBAC permissions follow least privilege principle

### Testing & Validation
- [ ] `terraform plan` reviewed — **no unexpected destroys or replacements**
- [ ] Plan output shows only expected changes
- [ ] Tested in target environment (if applicable)
- [ ] State file integrity confirmed (no manual edits)
- [ ] Dependencies between modules validated

### Documentation
- [ ] README updated (if module changed)
- [ ] Variables documented in variables.tf
- [ ] Outputs documented in outputs.tf
- [ ] Runbook updated (if operational changes)

### Review Process
- [ ] All PR comments resolved
- [ ] Breaking changes communicated to team
- [ ] Rollback plan documented (for high-risk changes)

---

## Breaking Changes
<!-- List any breaking changes or "None" -->


## Rollback Plan
<!-- How to revert if deployment fails. Can be "Standard terraform revert" or describe specific steps -->


## Terraform Plan Output
<details>
<summary>Show plan (required for resource changes)</summary>
 
```hcl
# Paste full terraform plan output here
# Include resource counts: X to add, Y to change, Z to destroy

```
 
</details>

## Additional Notes
<!-- Any other context, dependencies, or considerations for reviewers -->
 