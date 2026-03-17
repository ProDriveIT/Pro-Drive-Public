# Service-Desk-Scripts — Repository Snapshot

A high-level snapshot for onboarding, technical overview, improvement roadmap, and documentation audit.  
**Generated:** January 2026

---

## 1. Project Overview

| Aspect | Description |
|--------|-------------|
| **Project Name** | Service Desk Scripts |
| **Purpose** | Central repository for MSP (Managed Service Provider) operations: scripts, runbooks, reports, and project notes. Supports KPI automation, endpoint management, integrations (Datto RMM, RotaCloud, Inforcer), client deployments, and reporting. |
| **Technology Stack** | **Primary:** PowerShell 5.1+. **Modules:** Az.Accounts, Az.Storage, ImportExcel, DnsServer, DattoRMM. **Platforms:** Azure (Automation, Logic Apps, Blob, Managed Identity), SharePoint/Graph, Autotask, Office 365. **Supporting:** Batch files, JSON configs, Markdown docs. |
| **Project Type** | Script/automation repository — collections of runbooks, integrations, device scripts, and reporting tooling (not a single deployable app). |
| **Target Audience** | Internal MSP team (Pro Drive IT): engineers, operations, and anyone running or extending service-desk automation. |
| **Current Status** | **Active production use.** KPI pipeline and integrations are in use; some areas (e.g. schedule scripts) have overlapping variants. Maturity: operational with documented technical debt. |

---

## 2. Architecture Summary

### Overall Architecture

- **No single runtime app.** The repo is a **folder-organized library** of scripts and configs. Execution is by area: Azure Automation runbooks, Datto RMM components, local/on-demand scripts, and scheduled Logic Apps.
- **Main pipeline:** Autotask email → Logic App mailbox monitor → Azure Blob Storage → Azure Automation runbook (`Process-AllKPIs`) → JSON/Excel → Logic App SharePoint updater → Container/SharePoint → KPI files and HTML reports.

### Key Components

| Component | Location | Role |
|-----------|----------|------|
| KPI processing | `01-Operations/Runbooks/` | `Process-AllKPIs.ps1` (core), `Generate-KPI-Reports.ps1`; modules: KPI-Functions, Period-Calculator, Report-Generator, SharePoint-KPI-Update, KPI-AI-Summary, Skills-Behaviors |
| KPI infrastructure | `01-Operations/Infrastructure/` | Azure RG, Storage, Automation Account, Logic App, schedules, module/runbook upload |
| Azure Cost Reporter | `01-Operations/Azure-Cost-Reporter/` | Multi-tenant cost reporting (Cost API, export) |
| Endpoint/device | `03-Endpoints/Device Management/` | VPN/DNS, WinGet, Windows 11 upgrade, profiles, SMTP monitor, Datto RMM components, etc. |
| Platforms | `02-Platforms/` | AD (GPO reporting), Intune, SharePoint, Share Registrars (failover) |
| Integrations | `04-Integrations/` | DattoRMM (device/report/reboot), RotaCloud (holidays/scheduler), Inforcer (policies/CIS) |
| Projects | `05-Projects/` | Copilot agents, Managed Identity automation, Golden Image/AVD, Container (SharePoint job) |
| Client work | `06-Clients/` | VPN deployments (e.g. Humbly Grove, TF Bunker), client-specific scripts |
| Reports | `07-Reports/` | Autotask (ticket quality, time allocation), Client (value-add), Azure, examples |
| Quick jobs | `09-Quick-Jobs/` | Ad hoc scripts (e.g. cleanup-fslogix, cleanup-sage) |

### Data Flow

- **KPI pipeline:** Autotask Excel (time entries, AISP, NRR) → Blob → `Process-AllKPIs` (Period-Calculator, KPI-Functions) → SharePoint Excel KPI files → `Generate-KPI-Reports` (Report-Generator, optional KPI-AI-Summary) → HTML to SharePoint/Teams.
- **Integrations:** Datto RMM API (config in `04-Integrations/DattoRMM-Integration`); RotaCloud API (holidays/scheduling); Inforcer for policy/CIS.
- **Reports:** Autotask/Excel inputs → PowerShell (e.g. `Generate-MonthlyTimeAllocationReport`, `Format-TicketQualityForCopilot`) → CSV/HTML; Client reports from local data.

### External Dependencies

- **Azure:** Subscription, Storage, Automation Account, Logic Apps, Managed Identity.
- **SaaS:** Autotask (reports to mailbox), SharePoint/Graph (KPI files, reports), Office 365 (mailbox), Datto RMM API, RotaCloud API, Inforcer.
- **PowerShell modules:** Az.*, ImportExcel, DattoRMM, DnsServer (where used); OpenAI for KPI-AI-Summary when enabled.

### Design Patterns

- **Verb-Noun.ps1** naming convention for scripts.
- **Modular runbooks:** Shared logic in `.psm1` modules (e.g. `KPI-Functions.psm1`, `Period-Calculator.psm1`), packaged as `.zip` for Azure Automation.
- **Config separation:** JSON/config templates and examples; secrets in `.gitignore` (e.g. `tenants.json`, `sp-credentials.json`, `DattoRMM-SecureConfig.ps1`).
- **Simplicity rule:** `.cursor/rules/script-creation-logic.mdc` — minimal checks/logs, least code to achieve the goal.

---

## 3. Repository Structure Analysis

### Directory Organization

```
01-Operations/     # Runbooks, Infrastructure, Azure Cost Reporter
02-Platforms/       # AD, Intune, SharePoint, Share Registrars
03-Endpoints/       # Device Management (VPN, DNS, WinGet, Windows 11, etc.)
04-Integrations/    # DattoRMM, RotaCloud, Inforcer
05-Projects/        # Copilot, Managed Identity, GoldenImage, Container
06-Clients/         # Client-specific (VPN deployments, etc.)
07-Reports/         # Autotask, Client, Azure, Examples, Manual Data
08-Assets/          # Images and assets
09-Quick-Jobs/      # Ad hoc scripts
10-Archive/         # Deprecated/historical (REPO-STRUCTURE references 99-Archive; use 10-Archive)
Documentation/      # REPO-STRUCTURE, KPI flow, infrastructure summary, guides
.cursor/            # Repo rules (script-creation-logic)
.tasks/             # Task files for this repo
```

### Key Files and Directories

| Path | Purpose |
|------|---------|
| `README.md` | Repo intro; points to `Documentation/REPO-STRUCTURE.md` and top-level folders |
| `Documentation/REPO-STRUCTURE.md` | Folder mapping and rules |
| `Documentation/operations-infrastructure-runbooks-summary.md` | Infrastructure + runbook inventory, core vs supporting vs legacy |
| `Documentation/KPI-Calculation-Flow-Complete.md` | End-to-end KPI calculation and data flow |
| `01-Operations/Runbooks/Process-AllKPIs.ps1` | Main KPI runbook entry |
| `01-Operations/Runbooks/Generate-KPI-Reports.ps1` | KPI report generation entry |
| `01-Operations/Infrastructure/README-Azure-KPI-Automation.md` | Azure KPI setup and architecture |
| `01-Operations/Infrastructure/azure-kpi-config.json` | Environment config (generated; may be gitignored) |
| `04-Integrations/DattoRMM-Integration/` | Datto RMM scripts and config |
| `05-Projects/ManagedIdentity-Automation/` | Multi-tenant Intune/identity automation |

### Configuration Files

- **Environment/build:** No single solution or package manager; PowerShell and OS are the runtime. Azure config: `01-Operations/Infrastructure/azure-kpi-config.json`, `schedule-config.json`.
- **Secrets (gitignored):** Excel outputs, tenant/SP credentials, Azure Cost Reporter config (`tenants.json`, `sp-credentials.json`), `DattoRMM-SecureConfig.ps1`, `**/FUNCTION-CREDENTIALS.md`, etc.
- **Examples:** `tenants.json.example`, `DattoRMM-ConfigTemplate.ps1`, `rota-config.json`, etc.

### Entry Points

- **KPI automation:** Triggered by Logic App (mailbox + schedule); runbooks `Process-AllKPIs.ps1` and `Generate-KPI-Reports.ps1` in Azure Automation.
- **Local/on-demand:** Any `.ps1` or `.bat` run manually or via task scheduler (e.g. `Run-CostReport.ps1`, `Launch-AllReports.bat`, Datto RMM components).
- **Datto RMM:** Scripts in `03-Endpoints/Device Management/` and `04-Integrations/DattoRMM-Integration/Scripts/` deployed as components.

### Build and Deploy

- **No CI/CD in repo.** No Azure Pipelines or GitHub Actions workflows found.
- **Deploy:** Manual — run Infrastructure scripts (e.g. `Azure-KPI-Automation-Setup.ps1`, `Upload-AutomationModules.ps1`, `Upload-Runbook.ps1`), or Datto RMM component upload.
- **Containers:** `05-Projects/Container/` has Dockerfile and scripts for SharePoint update job.

---

## 4. Feature Analysis

### Core Features

- **KPI automation:** Ingest Autotask reports from email → Blob, compute Week/Month/Quarter KPIs, update SharePoint Excel, generate HTML reports (optional AI summary).
- **Azure Cost Reporter:** Multi-tenant Azure cost reporting.
- **Endpoint/device:** VPN/DNS (e.g. CSL), Windows 11 upgrade prep, WinGet, user profiles, SMTP monitor, Huntress, etc.
- **Integrations:** Datto RMM (device estate, reboot, components), RotaCloud (holidays/scheduling), Inforcer (policies, CIS).
- **Platforms:** AD GPO reporting, Intune repair/enrollment, SharePoint preservation hold, Share Registrars failover.
- **Reports:** Autotask ticket quality and time allocation; client value-add; examples and manual data entry guides.
- **Projects:** Copilot agents (e.g. Meeting Minutes, Sustainability), Managed Identity/Intune automation, Golden Image/AVD, SharePoint update container.

### User Workflows

1. **Weekly/monthly KPI:** Autotask sends reports → Logic App → Blob → Automation runs `Process-AllKPIs` → SharePoint updated → `Generate-KPI-Reports` → HTML to Teams/SharePoint.
2. **Ad hoc reports:** Run `Generate-MonthlyTimeAllocationReport.ps1`, `Generate-ClientValueAddReport.ps1`, or launch batches (e.g. `Launch-AllReports.bat`).
3. **Device management:** Run scripts locally or via Datto RMM components (VPN, DNS, upgrades, reboots).
4. **Multi-tenant:** Managed Identity automation and Azure Cost Reporter for multiple tenants.

### API Endpoints

- No REST API hosted in this repo. Scripts call **external** APIs: Azure (ARM/Storage/Graph), Datto RMM, RotaCloud, SharePoint/Graph, Autotask (via exported data).

### Database Schema

- No database in repo. Data lives in **Excel (SharePoint)**, **Azure Blob**, **JSON configs**, and **CSV** outputs.

### Authentication

- **Azure:** Managed Identity for Automation runbooks; service principal/certificate for local (e.g. ManagedIdentity-Automation, Azure Cost Reporter).
- **Integrations:** API keys/secrets in secure config (Datto RMM, RotaCloud); OAuth/Graph for SharePoint/Teams.
- **Secrets:** Stored outside repo (Key Vault, local config, env); repo holds templates and examples only.

---

## 5. Development Setup

### Prerequisites

- **PowerShell:** 5.1 or higher (7.x supported where not constrained by Azure Automation).
- **Modules:** Az.Accounts, Az.Storage, ImportExcel (KPI runbooks); DnsServer (DNS scripts); DattoRMM (integration scripts). See `#Requires` in scripts.
- **Azure:** Subscription, permissions for Automation, Storage, Logic Apps, Key Vault where used.
- **Optional:** Docker for Container project.

### Installation Process

1. Clone repo: `git clone <repo-url>` into chosen path.
2. Open folder in editor (e.g. VS Code/Cursor).
3. Install PowerShell modules as needed, e.g.:
   - `Install-Module Az.Accounts, Az.Storage, ImportExcel -Scope CurrentUser`
   - `Install-Module DattoRMM -Force` (for DattoRMM integration).
4. For Azure KPI: follow `01-Operations/Infrastructure/README-Azure-KPI-Automation.md` and `AZURE-SETUP-CHECKLIST.md`.
5. Copy config examples to actual config files and fill secrets (never commit secrets).

### Development Workflow

- Place new work in the appropriate top-level folder; use `Verb-Noun.ps1`; add a short `README.md` in new subfolders if useful.
- Follow `.cursor/rules/script-creation-logic.mdc`: keep scripts simple, minimal code.
- When moving folders, update any script paths that reference them (per REPO-STRUCTURE).

### Testing Strategy

- **No automated test suite.** No Pester or `*.Tests.ps1` files found.
- Testing is manual: run scripts locally or in Automation with test parameters; some areas have small test scripts (e.g. Copilot, Managed Identity).

### Code Quality

- **Linting/formatting:** No repo-wide PSScriptAnalyzer or formatter config found.
- **Quality:** Relies on convention (Verb-Noun, #Requires) and the simplicity rule; no gates or CI.

---

## 6. Documentation Assessment

| Area | Status | Notes |
|------|--------|-------|
| **README** | Good | Short; points to REPO-STRUCTURE and folders; could add prerequisites and quick start. |
| **Code documentation** | Mixed | Many runbooks have .SYNOPSIS/.DESCRIPTION/.PARAMETER; modules vary; many scripts have minimal comments. |
| **API documentation** | N/A | No APIs hosted here; integration docs (DattoRMM, RotaCloud) in their folders. |
| **Architecture** | Good | REPO-STRUCTURE, operations-infrastructure-runbooks-summary, KPI-Calculation-Flow-Complete, README-Azure-KPI-Automation. |
| **User/operational** | Good | Setup checklists, workflow summaries, runbook READMEs, SharePoint/Autotask guides. |

**Gaps:** No CONTRIBUTING.md, CHANGELOG.md, SECURITY.md; no single “quick start” or prerequisites doc; 06-Clients/07-Reports/08-Assets/09-Quick-Jobs READMEs are one-liners.

---

## 7. Missing Documentation Suggestions

| Document | Suggested Location | Purpose |
|----------|--------------------|---------|
| **PRD** | `/Documentation/requirements/PRD.md` | Product/scope for major initiatives (e.g. KPI pipeline, integrations). |
| **ADRs** | `/Documentation/decisions/` | Architecture decisions (e.g. daily rolling data, Logic App vs Function). |
| **API docs** | `/Documentation/api/` or links in README | Document external APIs and usage (Datto RMM, RotaCloud, Graph) if not already in integration folders. |
| **Deployment guide** | `/Documentation/deployment/` or section in README | Central place for Azure, Datto RMM, and container deploy steps. |
| **Contributing** | `CONTRIBUTING.md` | How to add scripts, naming, where to put things, PR expectations. |
| **Changelog** | `CHANGELOG.md` | Notable changes per version or release. |
| **Security** | `SECURITY.md` | How to report vulnerabilities; handling of secrets and credentials. |

**Templates:**

- **README:** Add “Prerequisites”, “Quick start (3 steps)”, “Where to find help” (see below).
- **PRD:** Sections: Goal, Scope, Users, Success Criteria, Out of Scope, References.
- **Architecture:** Use `Documentation/`; add `Documentation/architecture/` if you want ADRs and diagrams in one place.
- **API:** Per-integration under `04-Integrations/<name>/Documentation/` or central `Documentation/api/`.
- **CONTRIBUTING:** Folder map, Verb-Noun, README in new folders, no secrets, where to ask questions.

---

## 8. Technical Debt and Improvements

| Category | Issue | Recommendation |
|----------|--------|----------------|
| **Code quality** | Overlapping schedule scripts: `Configure-WeeklySchedule.ps1`, `-Simple`, `-Fixed` (see operations-infrastructure-runbooks-summary). | Pick one path; document and deprecate or remove the others. |
| **Code quality** | `KPI-Functions.psm1` has duplicate/legacy logic (e.g. `Get-IndividualEngineerMetrics`). | Single source of truth; remove or clearly mark legacy. |
| **Performance** | Large KPI runbook (Process-AllKPIs ~1500+ lines); big Excel/JSON in memory. | Consider splitting or streaming where feasible; profile heavy operations. |
| **Security** | Secrets in config files (outside repo); some docs mention credentials. | Ensure all guides say “never commit secrets”; recommend Key Vault for Azure. |
| **Scalability** | Single Automation account and runbook for all KPI periods. | Acceptable for current scale; document limits and scaling approach if tenants/reports grow. |
| **Dependencies** | Module versions not pinned (e.g. Az.*, ImportExcel, DattoRMM). | Add a `Documentation/requirements.md` or README section listing required modules and minimum versions. |

---

## 9. Project Health Metrics

| Metric | Assessment |
|--------|------------|
| **Code complexity** | Medium. Many small scripts; KPI runbook and modules are the most complex; good modularization in Operations. |
| **Test coverage** | None. No Pester or automated tests. |
| **Documentation** | Good for Operations and KPI; thin for Endpoints/Quick-Jobs; no CONTRIBUTING/CHANGELOG/SECURITY. |
| **Maintainability** | Good. Clear structure, REPO-STRUCTURE, and runbook summary; would improve with less overlap and one place for “how to run”. |
| **Technical debt** | Moderate. Duplicate/legacy logic in KPI-Functions; multiple schedule scripts; no tests or version pinning. |

---

## 10. Recommendations and Next Steps

### Critical

- **Secrets:** Ensure no credentials in repo; document “no secrets in Git” and use of Key Vault/secure config in README or SECURITY.md.
- **Single schedule path:** Resolve Configure-WeeklySchedule variants and document the single supported path.

### Documentation

- Add **Quick start** (3 steps) to README (see below).
- Add **CONTRIBUTING.md** (where to put what, Verb-Noun, README in new folders).
- Add **SECURITY.md** (reporting, handling of secrets).
- Optionally add **CHANGELOG.md** and **Documentation/requirements/PRD.md** (and `/Documentation/decisions/` for ADRs).

### Code Quality

- Consolidate KPI-Functions: one clear implementation, remove or isolate legacy.
- Document required PowerShell modules and minimum versions (e.g. in README or `Documentation/requirements.md`).
- Introduce Pester for critical modules (e.g. Period-Calculator, KPI-Functions) if maintenance grows.

### Feature Gaps

- No repo-level CI (lint, tests, deploy). Consider PSScriptAnalyzer and optional Pester in CI for main runbooks.
- No dependency manifest (e.g. requirements.psd1 or a doc) for Automation account modules.

### Infrastructure

- Document deployment in one place: Azure KPI, Datto RMM, Container.
- If multiple people deploy: consider simple runbooks or checklists in `Documentation/deployment/`.

---

## Quick Start (3 Steps)

1. **Clone and open:**  
   `git clone <repo-url>` then open the repo folder in your editor.

2. **Install PowerShell modules:**  
   `Install-Module Az.Accounts, Az.Storage, ImportExcel -Scope CurrentUser`  
   (Add DattoRMM, DnsServer, etc. if you work on those areas.)

3. **Run something local:**  
   From repo root, e.g.  
   `.\09-Quick-Jobs\cleanup-fslogix.ps1`  
   or follow `01-Operations\Infrastructure\README-Azure-KPI-Automation.md` for Azure KPI (requires Azure login and config).

---

## Key Contact Points

| Need | Where |
|------|--------|
| **Repo layout** | `Documentation/REPO-STRUCTURE.md` |
| **KPI pipeline** | `01-Operations/Infrastructure/README-Azure-KPI-Automation.md`, `Documentation/operations-infrastructure-runbooks-summary.md` |
| **Contributing** | Not yet; suggest adding `CONTRIBUTING.md` and linking from README |
| **Issues / help** | Use repo issue tracker (if enabled) or internal team process |

---

## Related Resources

- **Azure Automation:** [Azure Automation runbooks](https://learn.microsoft.com/en-us/azure/automation/automation-runbook-types)
- **Datto RMM:** [DattoRMM PowerShell module](https://github.com/aaronengels/DattoRMM) (see `04-Integrations/DattoRMM-Integration/README.md`)
- **ImportExcel:** [ImportExcel module](https://github.com/dfinke/ImportExcel)
- **KPI flow:** In-repo `Documentation/KPI-Calculation-Flow-Complete.md`

---

## Project Roadmap (from codebase)

- **Documented:** Migration to daily rolling data (365 days), Azure-hosted KPI pipeline, Managed Identity for multi-tenant Intune, Copilot agents (Meeting Minutes, Sustainability, KPI Analysis).
- **Implied:** Consolidate schedule scripts; clean up KPI-Functions legacy; possibly add tests and CI for core runbooks. No formal roadmap file found — consider adding `Documentation/roadmap.md` or a “Next steps” section in README.

---

*This snapshot is a point-in-time overview. Update it when structure, architecture, or practices change.*
