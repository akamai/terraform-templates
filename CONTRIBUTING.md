# Contributing

When contributing to this repository, please first discuss the change you wish to make via issue preferably a GitHub Issue, email, or any other method with the owners of this repository before making a change.

## Table of Contents

- [Prerequisites](#prerequisites)
  - [Setup Pre-Commit Hooks](#setup-pre-commit-hooks)
- [Repository Architecture](#repository-architecture)
  - [Modular Design](#modular-design)
  - [Directory Structure](#directory-structure)
- [Development Workflow](#development-workflow)
  - [1. Create Feature Branch](#1-create-feature-branch)
  - [2. Make Changes](#2-make-changes)
  - [3. Commit with Conventional Commits](#3-commit-with-conventional-commits)
  - [4. Push and Create Pull Request](#4-push-and-create-pull-request)
  - [5. Integration Testing](#5-integration-testing)
  - [6. Promote to Production](#6-promote-to-production)
  - [Hotfix Workflow](#hotfix-workflow)
- [GitHub Workflows](#github-workflows)
  - [1. PR Validation](#1-pr-validation-githubworkflowspr-validationyml)
  - [2. Terraform Docs Automation](#2-terraform-docs-automation-githubworkflowstf-docsyml)
  - [3. Release Automation](#3-release-automation-githubworkflowsreleaseyml)
  - [4. Template Integration Full Lifecycle](#4-template-integration-full-lifecycle-githubworkflowsintegrationyml)
  - [5. Akamai Credentials Expiry Monitor](#5-akamai-credentials-expiry-monitor-githubworkflowsakamai-credentials-expiryyml)
  - [6. Automated Backmerge](#6-automated-backmerge-githubworkflowsreleaseyml)
- [Branching Strategy](#branching-strategy)
  - [Branch Purposes](#branch-purposes)
  - [Branch Protection Rules](#branch-protection-rules)
  - [Branch Naming Convention](#branch-naming-convention)
- [Commit Conventions](#commit-conventions)
  - [Format](#format)
  - [Types](#types)
  - [Breaking Changes](#breaking-changes)
  - [Scopes (Optional)](#scopes-optional)
  - [Examples](#examples)
- [Pull Request Process](#pull-request-process)
  - [Creating a Pull Request](#creating-a-pull-request)
  - [PR Checklist](#pr-checklist)
- [Module Versioning](#module-versioning)
  - [Using Modules in Templates](#using-modules-in-templates)
  - [Updating Module Versions](#updating-module-versions)
- [Testing](#testing)
  - [Local Testing](#local-testing)
  - [Debug Mode](#debug-mode)
  - [Terraform Commands](#terraform-commands)
- [Versioning and Changelog](#versioning-and-changelog)
  - [Automated Process](#automated-process)
  - [Manual Override (Emergency Only)](#manual-override-emergency-only)

## Prerequisites

**Required:**
* [Terraform >= 1.14.0](https://developer.hashicorp.com/terraform/downloads?product_intent=terraform)
* [PowerShell 7+](https://github.com/PowerShell/PowerShell) (not Windows PowerShell 5.1)
* [Akamai PowerShell >= 3.0.0](https://techdocs.akamai.com/powershell/docs/overview)
* [`pre-commit`](https://pre-commit.com/) - Pre-commit hook framework
* [`terraform-docs`](https://terraform-docs.io/) - Auto-generates module documentation
* [`tflint`](https://github.com/terraform-linters/tflint) - Terraform linting
* [`trivy`](https://github.com/aquasecurity/trivy) - Security scanning

### Setup Pre-Commit Hooks

**You must install pre-commit hooks** to ensure code quality before committing:

```bash
pre-commit install
```

This installs hooks for both `pre-commit` and `commit-msg` stages:
- **Pre-commit stage**: Formats code, generates docs, runs linting
- **Commit-msg stage**: Validates conventional commit message format

To manually run all checks:

```bash
pre-commit run --all-files   
```

**Why required?** The hooks enforce:
- Code formatting (`terraform fmt`)
- Up-to-date documentation (`terraform-docs`)
- Linting best practices (`tflint`)
- Security scanning (`trivy`)
- **Conventional commit message format** - Validates at commit time before you push
- The PR validation workflow will **fail** if any of the above checks are caught

Pre-commit hooks catch these issues locally before the PR validation workflow runs. 

## Repository Architecture

### Modular Design

This repository uses a **modular PowerShell architecture** to manage Terraform deployments. The `deploy.ps1` script orchestrates template-specific handlers through a clean separation of concerns:

**Core Components:**
- **`lib/core/`** - Shared functionality used across all templates
  - `TerraformRunner.psm1` - Terraform execution wrapper (init, plan, apply, destroy)
  - `ModulesSync.psm1` - Modules download and source argument relevant updates
  - `Validation.psm1` - Product ID validation and tfvars parsing
  - `Logger.psm1` - Logging and output formatting

- **`lib/templates/`** - Template-specific handlers (one per template type)
  - `AAP.psm1` - App & API Protector configuration handler
  - `AAPASM.psm1` - AAP + Advanced Security Management handler  
  - `BMP.psm1` - Bot Management handler
  - `CPS.psm1` - Certificate Provisioning System handler
  - `DOM.ps1` - Domain Ownership Management handler
  - `EDNS.psm` - Edge DNS handler
  - `DS2.psm1` - DataStream 2 configuration handler
  - `PropertyManager.psm1` - Property Manager configuration handler (serves both `pm` → `new-property` and `pm-media` → `new-property-media`)

- **`deploy.ps1`** - Main orchestration script
  - Maps template types to handlers via hashtables
  - Loads appropriate template module dynamically
  - Delegates all template-specific logic to modules

**Design Principles:**
- **Separation of Concerns** - Template-specific quirks isolated in template modules
- **DRY (Don't Repeat Yourself)** - Common Terraform operations in core modules
- **Extensibility** - Add new templates by creating a new template module
- **Testability** - Each module can be tested independently

### Directory Structure

```
terraform-templates/
├── deploy.ps1                    # Main orchestration script
├── lib/                          # PowerShell module library
│   ├── core/                     # Shared functionality
│   │   ├── TerraformRunner.psm1  # Terraform execution wrapper
│   │   ├── ModulesSync.psm`      # Modules downloader
│   │   ├── Validation.psm1       # Product/tfvars validation
│   │   └── Logger.psm1           # Logging utilities
│   └── templates/                # Template-specific handlers
│       ├── AAP.psm1              # AAP template handler
│       ├── AAPASM.psm1           # AAP+ASM template handler
│       ├── BMP                   # Bot Manager handler
│       ├── CPS.psm1              # CPS handler
│       ├── DOM.psm1              # Domain Ownership Manager handler
│       ├── EDNS.psm1             # Edge DNS handler
│       ├── DS2.psm1              # DataStream 2 handler
│       └── PropertyManager.psm1  # Property Manager handler (pm + pm-media)
├── tests/
│   ├── deploy.Tests.ps1          # Deploy script tests
│   └── pester.config.ps1         # Pester Module configuration settings
├── new-aap-configuration/        # AAP template files
├── new-aapasm-configuration/     # AAP+ASM template files
├── new-bmp-endpoints/            # BMP template files
├── new-*-cert/                   # CPS certificate templates
├── new-dom/                      # Domain Ownership Manager template files
├── new-ds2/                      # DataStream 2 template files
├── new-edns/                     # Edge DNS template files
├── new-property/                 # Property Manager template files (web delivery)
└── new-property-media/           # Property Manager template files (Adaptive Media Delivery)
```

## Development Workflow

### 1. Create Feature Branch

Always branch from `integration`, not `main`. See [Branch Naming Convention](#branch-naming-convention) for required format.

```bash
git checkout integration
git pull origin integration
git checkout -b feat/add-custom-rate-policies
```

### 2. Make Changes

- Follow Terraform best practices
- Update the tests suites accordingly (new templates, deployment script)
- Include new templates in the Github Workflows if needed:
   - terraform validate
   - tflint
   - terraform-docs
- Update documentation:
   - `main.tf` comments 
   - `.tfvars.dist` examples
   - Include new templates in the `.pre-commit-config.yaml`
- Test locally using `deploy.ps1`
- Pre-commit hooks will auto-run on `git commit` (formats code, updates `README.md`)
   - Or run manually: `pre-commit run --all-files`

#### Adding New Templates (Manual)

To add a new template type (e.g., EdgeWorkers, ImageManager):

1. **Create template module** in `lib/templates/`:
   ```powershell
   # lib/templates/EdgeWorkers.psm1
   using module ../core/TerraformRunner.psm1
   using module ../core/Validation.psm1
   using module ../core/Logger.psm1

   class EdgeWorkersTemplate {
       [string]$TemplateName
       [string]$Environment
       [string]$TemplateFolder
       
       EdgeWorkersTemplate([string]$env, [string]$folder) {
           $this.TemplateName = "EdgeWorkers"
           $this.Environment = $env
           $this.TemplateFolder = $folder
       }
       
       [void]ValidatePrerequisites([hashtable]$params) {
           # Validation logic
       }
       
       [hashtable]BuildTerraformVars([hashtable]$params) {
           # Build runtime variables
           return @{}
       }
       
       [void]Deploy([hashtable]$params) {
           # Deploy logic using core modules
       }
       
       [void]Destroy([hashtable]$params) {
           # Destroy logic
       }
   }
   
   Export-ModuleMember -Variable EdgeWorkersTemplate
   ```

2. **Update deploy.ps1**:
   - Add to `ValidateSet` in `TemplateType` parameter
   - Add to `$templateModuleMap` hashtable
   - Add to `$templateFolderMap` hashtable
   - Add switch case in template routing section

3. **Create tests** in `tests/lib-modules.Tests.ps1`:
   ```powershell
   Describe "Template Module - EdgeWorkers" {
       It "Should load EdgeWorkers template module" {
           { Import-Module "$RepoRoot/lib/templates/EdgeWorkers.psm1" -Force } | Should -Not -Throw
       }
   }
   ```

4. **Update documentation**:
   - Update this file (CONTRIBUTING.md) if needed
   - Add template-specific guidance to README.md
   - Create migration examples

#### Adding a New Template (Agentic)

Adding a new template type requires coordinated changes across three areas: a new Terraform configuration directory, a new PowerShell module in `lib/templates/`, and registration entries in `deploy.ps1`. The mandatory structure, naming conventions, and test requirements are documented in the dedicated Copilot skill.

**If you are using GitHub Copilot in VS Code**, ask:
> *"I need to add a new template for [product name]"*

Copilot will automatically load the `add-new-template` skill and guide you through every step interactively.

**If you are using GitHub Copilot CLI or Claude Code**, explicitly load the skill file at the start of your session:
> *"Read .github/skills/add-new-template/SKILL.md then help me add a new template for [product name]"*

These tools can read and follow the skill procedure but do not auto-discover VS Code skills.

**If you are not using an AI coding agent**, read the skill files directly:

| File | Contents |
|---|---|
| [`.github/skills/add-new-template/SKILL.md`](.github/skills/add-new-template/SKILL.md) | 7-step checklist: naming conventions, directory layout, module structure, `deploy.ps1` registration, and testing |
| [`.github/skills/add-new-template/references/psm1-anatomy.md`](.github/skills/add-new-template/references/psm1-anatomy.md) | Fully annotated module structure with all mandatory class members and exported functions |
| [`.github/skills/add-new-template/references/deploy-registration.md`](.github/skills/add-new-template/references/deploy-registration.md) | Exact edits required in `deploy.ps1` (three locations) |
| [`.github/skills/add-new-template/references/tests-reference.md`](.github/skills/add-new-template/references/tests-reference.md) | Copy-paste Pester test blocks for all four required locations in `tests/deploy.Tests.ps1` |
| [`.github/skills/add-new-template/assets/NewTemplate.psm1`](.github/skills/add-new-template/assets/NewTemplate.psm1) | Starter module with `{TemplateName}` placeholders ready to copy |

**Checklist summary** (full detail in the skill):
1. Choose a lowercase template type key and a PascalCase module name
2. Create `new-{name}/` Terraform directory with environment subdirectories
3. Create `lib/templates/{Name}.psm1` (class + `New-`, `Get-*ParamPolicy`, `Invoke-*`, `Export-ModuleMember`)
4. Register in `deploy.ps1`: `ValidateSet`, `$templateModuleMap`, `$templateFolderMap`
5. Add any new `deploy.ps1` parameters needed by the template
6. Smoke-test with `pwsh deploy.ps1 {key} -Env dev -Save -Dry`
7. Add Pester tests to `tests/deploy.Tests.ps1` (4 locations)

### 3. Commit with Conventional Commits

See [Commit Conventions](#commit-conventions) for required format.

```bash
git add .
git commit -m "feat(aap): add support for custom rate policies"
```

### 4. Push and Create Pull Request

```bash
git push origin feat/add-custom-rate-policies
```

Open PR against **`integration`** branch (not `main`). This triggers the **PR Validation workflow**. See [Pull Request Process](#pull-request-process) below.

### 5. Integration Testing

After PR is merged to `integration`:
- **Terraform Docs workflow auto-runs** - Updates template `README.md` files automatically
- Test the integrated changes thoroughly
- Verify multiple templates work together
- Confirm module version compatibility
- Template `README.md` files should now reflect latest changes (auto-committed by workflow)

### 6. Promote to Production

When ready for release, create PR from `integration` to `main`. Once merged, this triggers the **Release Automation workflow** which:
- Analyzes commits and determines version bump
- Updates `VERSION` file and `CHANGELOG.md`
- Creates Git tag and GitHub release

### Hotfix Workflow

Use this workflow when a **critical bug in production** needs to be fixed immediately, without waiting for changes currently in `integration` to be ready.

```
hotfix/* branch → main (release automation) → integration (automated backmerge PR)
```

**Steps:**

1. **Cut the hotfix branch from `main`** (not `integration`):
   ```bash
   git checkout main
   git pull origin main
   git checkout -b hotfix/fix-critical-issue
   ```

2. **Apply the fix and commit** using a `fix:` conventional commit:
   ```bash
   git commit -am "fix: resolve critical issue in rate policy"
   git push origin hotfix/fix-critical-issue
   ```

3. **Open a PR from `hotfix/*` → `main`**:
   - The `main-branch-protection` workflow validates the source is `hotfix/*` ✓
   - PR validation and tf-docs do **not** run (they only trigger on PRs/pushes to `integration`)
   - Once approved, merge the PR
   - This triggers the **Release Automation workflow** (patch version bump) ✓

4. **Merge the automated backmerge PR** (`main` → `integration`):
   - After the push to `main`, the release workflow opens a PR titled `chore: backmerge main (<tag>) into integration` (see [6. Automated Backmerge](#6-automated-backmerge-githubworkflowsreleaseyml)). Admin rights are **not** required; it only needs the normal `integration` approval.
   - Merge it with **Create a merge commit**. Do **not** squash or rebase, or `main` and `integration` will drift apart.
   - `pr-validation` is skipped (source branch is `main`), and `tf-docs` is skipped on merge (the commit message matches the backmerge pattern).

5. **If the backmerge PR has conflicts**, do **not** use GitHub's "Resolve conflicts" editor. It would commit the resolution onto `main`. Resolve them on a `backmerge/*` branch instead:
   ```bash
   git fetch origin
   git checkout -b backmerge/fix-critical-issue origin/integration
   git merge origin/main
   # resolve conflicts, then:
   git commit
   git push origin backmerge/fix-critical-issue
   ```
   Open a PR from `backmerge/fix-critical-issue` → `integration` (merge commit, not squash), then close the automated backmerge PR. Because the source is not `main`, `pr-validation` runs on this PR; `tf-docs` is still skipped on merge.

   > **Admins:** pushing the backmerge directly (`git checkout integration && git merge origin/main && git push origin integration`) still works; `tf-docs` skips `Merge branch 'main'` and `Merge remote-tracking branch 'origin/main'` commits. The automated PR then closes itself once `integration` contains `main`.

## GitHub Workflows

Workflows 1–3 execute in sequence as code moves from feature branch → `integration` → `main`. Workflows 4–5 are on-demand / scheduled checks against the Akamai sandbox account.

### 1. PR Validation (`.github/workflows/pr-validation.yml`)

**Trigger:** Pull requests to `integration` branch

**Purpose:** Validate code quality and security before merging

**Note:** This workflow is **automatically skipped** when the source branch is `main` (i.e., during a hotfix backmerge PR). The code already passed production standards via the hotfix PR to `main`.

**Runs:**
1. **Terraform Format Check** - Ensures consistent formatting
2. **Terraform Validate** - Tests all templates (AAP, AAP+ASM, Property, etc)
3. **TFLint** - Static analysis for best practices
4. **Trivy Security Scan** - Identifies vulnerabilities (uploads to GitHub Security tab)
5. **Deployment Tests** - Tests for the `deploy.ps1` script
6. **Conventional Commits Check** (separate job) - Validates every non-merge commit message in the PR with `conventional-pre-commit` (same version as the local hook). Release automation relies on these messages, so a malformed `feat`/`fix` commit would otherwise silently skip a release.

**Required Secrets:**
- `DEPLOY_KEY` - SSH private key for accessing private module repository

**Note:** This workflow does NOT modify code. All checks are read-only validation.

### 2. Terraform Docs Automation (`.github/workflows/tf-docs.yml`)

**Trigger:** Pushes to `integration` branch (i.e., when PRs are merged)

**Purpose:** Auto-generate and commit updated `README.md` files for all templates

**Runs (example):**
1. **Generate terraform-docs for AAP Configuration** - Updates `new-aap-configuration/README.md`
2. **Generate terraform-docs for AAP/ASM Configuration** - Updates `new-aapasm-configuration/README.md`
3. **Generate terraform-docs for Property** - Updates `new-property/README.md`
4. **Auto-commit** - Pushes updated `README.md` files back to `integration` branch

**Note:** This workflow runs AFTER merge to `integration`, ensuring documentation stays in sync with code changes. It is **automatically skipped** when the push is a backmerge from `main`, preventing unnecessary doc regeneration. Recognized merge message formats:
- `Merge branch 'main'` (from `git merge main`)
- `Merge remote-tracking branch 'origin/main'` (from `git merge origin/main`)
- `Merge pull request #N from <owner>/main` (the automated backmerge PR)
- `Merge pull request #N from <owner>/backmerge/<name>` (a backmerge PR used to resolve conflicts)

### 3. Release Automation (`.github/workflows/release.yml`)

**Trigger:** Merges to `main` or `master` branch

**Purpose:** Create versioned releases with changelog and tags

**Runs:**
1. Analyzes conventional commits since last tag
2. Determines version bump (major/minor/patch)
3. Updates `VERSION` file
4. Generates/updates `CHANGELOG.md`
5. Commits changes with `[skip ci]` to prevent loops
6. Creates Git tag (e.g. `v1.2.3`)
7. Publishes GitHub release with extracted release notes

**Version Bump Logic:**
- Commits with `BREAKING CHANGE:` footer → **Major** (1.0.0 → 2.0.0)
- `feat:` or `feature:` → **Minor** (1.0.0 → 1.1.0)
- `fix:` or `bugfix:` → **Patch** (1.0.0 → 1.0.1)

### 4. Template Integration Full Lifecycle (`.github/workflows/integration.yml`)

**Trigger:**
- `workflow_dispatch` — manual run, pick templates + env from inputs.
- `pull_request` on paths under templates / `lib/**` / `deploy.ps1` / `ci/**`, **gated by the `run-integration` label**. PRs without the label do NOT trigger real activations.

**Purpose:** run the full save → activate-staging → destroy lifecycle for each modified template against the shared Akamai sandbox account, backed by Linode Object Storage for Terraform state.

**Design notes:**
- Two jobs: `detect` builds a dynamic matrix from `dorny/paths-filter` (PR) or dispatch inputs; `test` runs one row per template variant.
- CPS is intentionally excluded — cert issuance / third-party CSR flows are unsuitable for automated lifecycle.
- EDNS expands into two rows (`primary` + `secondary`); BMP is a single row that runs both phases sequentially.
- Every row destroys with `if: always()` — orphaned Akamai resources are the biggest risk.
- Concurrency group `akamai-sandbox-integration` serializes all runs to protect the shared contract from activation-queue collisions.

**Required repository secrets:**

| Secret | Purpose |
|---|---|
| `AKAMAI_EDGERC` | Full multi-section `.edgerc` file contents for the sandbox account |
| `TFVARS_AAP`, `TFVARS_AAPASM`, `TFVARS_PM`, `TFVARS_BMP`, `TFVARS_DS2` | Full `.tfvars` body materialized to `environments/test/test.tfvars` per template |
| `TFVARS_EDNS_PRIMARY`, `TFVARS_EDNS_SECONDARY` | EDNS zone tfvars (written as `primary.tfvars` / `secondary.tfvars`) |
| `LINODE_OBJECT_STORAGE_BUCKET` | Linode bucket for remote state |
| `LINODE_OBJECT_STORAGE_ACCESS_KEY` | Linode access key |
| `LINODE_OBJECT_STORAGE_SECRET_KEY` | Linode secret key |

**Required repository label:** `run-integration` — apply to a PR to opt-in to the lifecycle run.

**Adding a template to the matrix:**
1. Create `<template>/environments/test/` in the repo (empty is fine — CI materializes the tfvars).
2. Populate the matching `TFVARS_*` secret with a valid tfvars body pointing at the sandbox contract/group.
3. The workflow will automatically pick up the new template on the next label-gated run.

Templates whose `environments/test/` folder does not exist are **skipped** (not failed) with a `⚠️ skipped: no test env` line in the run summary, so you can roll templates onto the workflow incrementally.

### 5. Akamai Credentials Expiry Monitor (`.github/workflows/akamai-credentials-expiry.yml`)

**Trigger:**
- `schedule` — 06:00 UTC, Monday–Friday (scheduled runs only fire from the default branch, `main`).
- `workflow_dispatch` — manual run for testing.

**Purpose:** warn before the Akamai API credentials in `AKAMAI_EDGERC` (used by the integration workflow) expire, so the lifecycle tests don't start failing unexpectedly.

**How it works:**
1. `lookup-expiry` installs `Akamai.IAM` and calls `Get-IAMAPIClient -ClientID self -Credentials` with the `[default]` section of `AKAMAI_EDGERC`. It picks the credential whose `client_token` matches the secret (falling back to the soonest-expiring `ACTIVE` credential). The API client already has **API Client Administration** access, which this project requires anyway (see [Akamai API Configuration](README.md#akamai-api-configuration)).
2. `check-akamai-credentials` calls the reusable `_credential-expiry-check.yml` workflow. When the credential is within **14 days** of expiry (or already expired) it opens an issue titled **"🚨 ACTION REQUIRED: Rotate Akamai API Credentials"** (labels `credentials`, `security`) containing the rotation steps. Later runs add a reminder comment to that open issue instead of opening a new one.

Because the expiry date is read from Akamai, nothing needs updating after a rotation beyond the `AKAMAI_EDGERC` secret itself. If the lookup fails (e.g. the credentials are already expired or revoked) the run fails, which is itself the signal to rotate.

**Configuration:**

| Name | Type | Required | Purpose |
|---|---|---|---|
| `AKAMAI_EDGERC` | Secret | Yes | Same secret as the integration workflow; the `[default]` section is used |
| `AKAMAI_CREDENTIALS_OWNER` | Variable | No | GitHub username to assign the issue to and @mention |
| `AKAMAI_CREDENTIALS_EXPIRES_AT` | Variable | No | `YYYY-MM-DD` override; when set, the API lookup is skipped |

**Rotating the credentials:** follow the steps in the generated issue — create a new credential on the *same* API client in Control Center (so its API access levels are kept), update `AKAMAI_EDGERC`, verify with `.\deploy.ps1 -CredentialsCheck -Username <your-username>` and/or a **Tests (Full Lifecycle)** run, deactivate the old credential, then close the issue.

**Reusing for other credentials:** `_credential-expiry-check.yml` is generic (`workflow_call` inputs: `credential_name`, `credential_owner`, `expiry_date`, `issue_title`, `rotation_steps`, `expiry_threshold_days`). Add a small caller workflow per credential and give each a unique `issue_title`.

### 6. Automated Backmerge (`.github/workflows/release.yml`)

**Trigger:** Every push to `main` (runs after the Create Release job, whether or not a release was created)

**Purpose:** Keep `integration` in sync with `main` (hotfixes and the `chore(release)` VERSION/CHANGELOG commit) without requiring admin rights to bypass the `integration` ruleset

**Runs:**
1. Compares `integration...main`. If `main` has no file changes missing from `integration` (for example, only the empty `Merge pull request ... from integration` commit of a normal promotion), it does nothing.
2. If a `main` → `integration` PR is already open, it does nothing. The open PR picks up the new commits automatically.
3. Otherwise opens a PR `main` → `integration` using the `TEMPLATES_TOKEN` PAT, so the PR status checks run (PRs opened with `GITHUB_TOKEN` do not trigger workflows)

See [Hotfix Workflow](#hotfix-workflow) steps 4-5 for how to merge it and how to handle conflicts.

## Branching Strategy

This repository uses a **three-stage branching model** with automated CI/CD:

```
feature branch → integration (PR validation + auto-docs) → main (release automation)
                                                               ↑
                             hotfix/* branch ─────────────────┘
                             (then backmerged to integration via automated PR)
```

### Branch Purposes

| Branch | Purpose | Triggers |
|--------|---------|----------|
| **Feature branches** | Active development work | Nothing |
| **`integration`** | Pre-release testing and validation | **PR validation workflow** (on PR) + **Terraform Docs workflow** (on merge) |
| **`hotfix/*`** | Critical production fixes bypassing `integration` | **Main branch protection** (PR to `main`) + **Release automation** (on merge to `main`) |
| **`backmerge/*`** | Resolving conflicts when backmerging `main` into `integration` | **PR validation workflow** (on PR); tf-docs skipped on merge |
| **`main`/`master`** | Production-ready code | **Release automation workflow** + **automated backmerge PR** to `integration` |

### Branch Protection Rules

**Required for `integration` branch:**
- Require pull request reviews before merging
- Require status checks to pass (PR validation workflow)
- Require branches to be up to date before merging

**Required for `main` branch:**
- All of the above, plus:
- Restrict push access (only allow merges from `integration`)
- Require linear history (squash or rebase merges)

### Branch Naming Convention

Use descriptive branch names that match [commit types](#commit-conventions) for consistency:

**Format:** `<type>/<short-description>` or `<type>/<issue>-<short-description>`

**Examples:**
```bash
# New features
feat/custom-rate-policies
feat/DOHRMY-126-botman-integration

# Bug fixes
fix/rate-policy-import
fix/DOHRMY-456-state-file-conflict

# Hotfixes (critical production fixes - branched from main)
hotfix/fix-rate-policy-conflict
hotfix/DOHRMY-789-critical-security-patch

# Backmerges (only when the automated main → integration PR has conflicts)
backmerge/fix-rate-policy-conflict

# Documentation
docs/update-readme-examples

# Refactoring
refactor/module-structure

# Chores
chore/new-release-version
```

**Guidelines:**
- Use lowercase with hyphens (kebab-case)
- Be descriptive but concise (3-5 words max)
- Include issue/ticket number when applicable
- Match the commit type you'll use later
- Avoid special characters except hyphens and forward slashes

## Commit Conventions

This repository follows [Conventional Commits](https://www.conventionalcommits.org/) for automated changelog generation.

### Format

```
<type>(<scope>): <subject>
```

### Types

| Type | Purpose | Version Bump | Example |
|------|---------|--------------|---------|
| `feat:` | New features | Minor (1.0.0→1.1.0) | `feat(aap): add custom rate policies` |
| `fix:` | Bug fixes | Patch (1.0.0→1.0.1) | `fix(asm): correct match target config` |
| `docs:` | Documentation | None | `docs: update README examples` |
| `refactor:` | Code restructuring | None | `refactor: simplify module calls` |
| `chore:` | Maintenance | None (skipped) | `chore: update dependencies` |
| `test:` | Add or Update Tests | None | `test: deployment script` |

### Breaking Changes

To trigger a **major version bump**, include `BREAKING CHANGE:` in the commit body:

```bash
# Breaking change with body footer (triggers major bump)
git commit -m "feat: upgrade Akamai provider

BREAKING CHANGE: Provider v9.0 requires Terraform >= 1.9.0"

# Alternative multi-line format
git commit -m "feat: require PowerShell 7+" -m "BREAKING CHANGE: PowerShell 5.1 no longer supported"
```

**Note:** The `feat!:` syntax is NOT supported by the changelog action. Always use the `BREAKING CHANGE:` footer.

### Scopes (Optional)

Use scopes to indicate which template is affected:
- `(aap)` - App & API Protector template
- `(aapasm)` - AAP+ASM template  
- `(pm)` - Property Manager template (web delivery, `new-property`)
- `(pm-media)` - Property Manager template (Adaptive Media Delivery, `new-property-media`)
- `(deploy)` - deploy.ps1 script
- `(ci)` - CI/CD workflows
- `(docs)`: Documentation

### Examples

```bash
# Feature (minor bump)
git commit -m "feat(aap): add support for custom rate policies"

# Bug fix (patch bump)
git commit -m "fix(asm): correct match target configuration"

# Breaking change (major bump) - requires BREAKING CHANGE footer
git commit -m "feat: upgrade to Terraform 1.9" -m "BREAKING CHANGE: Terraform 1.8 no longer supported"

# Documentation (no version bump)
git commit -m "docs: update README with new examples"

# Chore (no version bump, excluded from changelog)
git commit -m "chore: update dependencies"
```

## Pull Request Process

### Creating a Pull Request

1. **Fork the project** (for external contributors) or create branch (for team members)

2. **Create feature branch from `integration`**:
   ```bash
   git checkout -b feat/your-feature-name integration
   ```

3. **Make your changes**:
   - Update code/templates
   - Update documentation (`main.tf`, `.tfvars.dist`)
   - Test with: `.\deploy.ps1 <template> -Env dev -Save -Dry`
   - Pre-commit hooks will run on commit (or manually: `pre-commit run --all-files`)

4. **Commit with conventional format**:
   ```bash
   git commit -m "feat(aap): add new feature"
   ```

5. **Push to remote**:
   ```bash
   git push origin feat/your-feature-name
   ```

6. **Create PR against `integration`**:
   ```bash
   # Option 1: Open repo in browser - GitHub will show "Compare & pull request" banner
   open https://github.com/jaescalo/terraform-templates/pulls
   
   # Option 2: Use GitHub CLI (requires 'gh' installed)
   gh pr create --base integration --title "feat(aap): add new feature" --body "Description of changes"
   ```

7. **Wait for PR validation to pass** - All checks must be green

8. **Address review feedback** if requested

8. **Merge to integration** - Test thoroughly

9. **Create PR from `integration` to `main`** when ready for release

### PR Checklist

Before submitting, ensure:

- [ ] Pre-commit hooks installed and run successfully
- [ ] Conventional commit format used (at least one semantic commit)
- [ ] Documentation updated (`main.tf`, inline comments, `.tfvars.dist`)
- [ ] Tested with `deploy.ps1` for affected templates
- [ ] Test suite/scenarios updated or created for the affected templates
- [ ] Module version references are pinned (never use `ref=main`)
- [ ] PR validation workflow passes (all checks green)

**Note:** Template `README.md` files are auto-generated by the Terraform Docs workflow after merge to `integration`, so you don't need to update them manually.

**Note:** If PR validation fails on formatting/docs, run `pre-commit run --all-files` locally and push the fixes.

## Module Versioning

### Using Modules in Templates

Always pin modules to specific versions using Git tags:

```hcl
module "security" {
  source = "git::https://github.com/akamai/terraform-templates-modules.git//aap/security?ref=v1.1.1"
  # ...
}
```

**Never use:** `ref=main` or `ref=master` in production templates.

### Updating Module Versions

When module repository changes (it follows the same release process):

1. **Update template references** in this repository:
   ```bash
   # Update all module source refs in affected templates
   # Example: new-aap-configuration/main.tf
   source = "git::ssh://...//aap/security?ref=v1.2.0"
   ```

3. **Test changes**:
   ```bash
   PS> .\deploy.ps1 aap -Env dev -Save -Dry
   ```

3. **Commit with semantic message**:
   ```bash
   git commit -m "feat: upgrade security module to v1.2.0"
   ```

## Testing

### Module Testing

Run Pester tests for the modular architecture:

```bash
# Install Pester if not already installed
Install-Module -Name Pester -Force -SkipPublisherCheck

# Run all tests
pwsh -Command "Invoke-Pester -Path ./tests/"

# Run specific test file
pwsh -Command "Invoke-Pester -Path ./tests/lib-modules.Tests.ps1"

# Run with detailed output
pwsh -Command "Invoke-Pester -Path ./tests/lib-modules.Tests.ps1 -Output Detailed"
```

**Test Coverage:**
- Core module loading (`TerraformRunner.psm1`, `Validation.psm1`, `Logger.psm1`)
- Template module loading (AAP, AAPASM, PropertyManager, CPS)
- Function exports and imports
- Integration with `deploy.ps1`

### Local Testing

Before submitting PR, test your changes:

```bash
PS> .\deploy.ps1 <template> -Env dev -Save

# or

# Dry-run (plan only, no changes)
PS> .\deploy.ps1 <template> -Env dev -Save -Dry

# Examples:
PS> .\deploy.ps1 aap -Env dev -Save -Dry
PS> .\deploy.ps1 aapasm -Env qa -Save -Dry
PS> .\deploy.ps1 pm -Env dev -Save -Dry
PS> .\deploy.ps1 pm-media -Env dev -Save -Dry
```

### Debug Mode

Enable detailed logging for troubleshooting:

```bash
PS> .\deploy.ps1 aap -Env dev -Save -Debug
# Logs saved to: ./new-aap-configuration/environments/dev/dev-akamai_tf.log
```

### Terraform Commands

While `deploy.ps1` is the primary interface, you can run Terraform directly for debugging:

```bash
cd new-aap-configuration
terraform init -backend-config="./environments/dev/config.backend"
terraform plan -var-file="./environments/dev/dev.tfvars"
```

**Note:** Direct Terraform usage bypasses state isolation and retry logic. It also relies on `backend.tf` (generated by `deploy.ps1`) being present at the template root — run `deploy.ps1` at least once (any subcommand, `-Dry` is fine) to have it written before invoking `terraform` directly.

### Remote Backend (`-BackendType`)

`deploy.ps1` supports any Terraform backend via the `-BackendType` parameter (`local` default, plus `s3`, `gcs`, `azurerm`, `remote`, etc.).

- For `local` (default): `config.backend` is auto-generated per env, unchanged from previous behavior.
- For any other value: the user MUST create `config.backend` in the env folder before running deploy.ps1. The file uses Terraform's `-backend-config=<file>` format. deploy.ps1 validates the file and never overwrites it.
   - Use `config.backend` at the template root for DOM, and `certificates/<cert>/config.backend` for CPS.
- `backend.tf` at the template root is regenerated on every run to declare the selected backend type. It is gitignored — never commit it.
- Template `versions.tf`/`provider.tf` files must **not** declare their own `backend "…" {}` block. `deploy.ps1` owns backend selection.

Example — Linode Object Storage:

```powershell
# ./new-aap-configuration/environments/prod/config.backend must exist with S3 keys first.
.\deploy.ps1 aap -Env prod -Save -BackendType s3 -Notes "..."
```

## Versioning and Changelog

### Automated Process

With the release workflow, versioning is **fully automated**:
- ✅ Commits analyzed for semantic prefixes
- ✅ `VERSION` file auto-updated on `main` branch
- ✅ `CHANGELOG.md` auto-generated with categorized entries
- ✅ Git tags created automatically
- ✅ GitHub releases published

**No manual changelog or version updates needed!**

**Note:** `VERSION` and `CHANGELOG.md` files in the `integration` branch may be outdated. The `main` branch is the single source of truth for releases. Always check the latest tag or `main` branch to see the current version.

### Manual Override (Emergency Only)

If automation fails, manually update:

1. **VERSION file** - Single line with semantic version
2. **CHANGELOG.md** - Add entry following existing format
3. **Git tag** - Create and push tag matching VERSION

## Questions or Issues?

- Open an issue: [GitHub Issues](https://github.com/akamai/terraform-templates/issues)

---

Thank you for contributing to the Terraform Templates!
