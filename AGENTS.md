# AGENTS.md

**Project:** Service Desk Docs  
**Intent:** Service desk documentation and operational reference: runbooks, scripts, RDS certificate, REPOSITORY-SNAPSHOT. Optimise for clarity, robustness, and easy handover.

---

## Scope and intent

- This folder is **service desk documentation**: runbooks, scripts, RDS-Update-Certificate, REPOSITORY-SNAPSHOT. Split from Service-Desk-Scripts; see Documentation/REPO-SPLIT-PLAYBOOK for mapping.
- **Definition of done:** Runbooks and docs accurate; scripts run without error; no secrets in repo.

---

## Dev environment

- **Runtime:** PowerShell 7+ (or as documented); Markdown / Obsidian for docs.
- **Install / setup:** Per README; use env or secure params for credentials. Optional: cursorkleosr workflow.
- **Run locally:** Per README and runbook/script entry points.

---

## Validate / test / deploy

- **Validate:** Run scripts with safe params; fix lint errors if applicable; update REPOSITORY-SNAPSHOT when structure changes.
- **Test:** Use test/sandbox; no production secrets in repo.
- **Deploy:** Per MSP process; no secrets in repo (env, Key Vault, or secure parameters).
- Before committing: ensure no secrets or tenant IDs committed.

---

## Project structure

- **Runbooks:** runbooks/ and root runbook .md files.
- **Scripts:** Root .ps1 or scripts/ as present.
- **Docs:** README.md, RDS-Update-Certificate.md, REPOSITORY-SNAPSHOT.md; Documentation/REPO-SPLIT-PLAYBOOK for mapping.

---

## Constraints

- **Security first:** No secrets, tenant IDs, or API keys in repo. Use env vars, Key Vault, or secure parameters.
- **Operational correctness over elegance.** Favour repeatable, explainable behaviour.
- Keep changes minimal and justified; document why when deviating from this file.

---

## Security / compliance

- Do **not** commit: passwords, connection strings, tenant IDs, API keys, or other secrets.
- Document auth method and where secrets live (e.g. env, Key Vault) for any automation.
