# service-desk-docs

## Scope
General service desk documentation and operational reference guides.

## Structure
- cursorkleosr/
- RDS-Update-Certificate.md
- REPOSITORY-SNAPSHOT.md
## Cursor workflow (KleoSr)

This repo uses the [KleoSr autonomous workflow](https://forum.cursor.com/t/guide-a-simpler-more-autonomous-ai-workflow-for-cursor-new-update/70688) for Cursor. For AI-assisted work:

1. Open cursorkleosr/project_config.md and cursorkleosr/workflow_state.md in Cursor.
2. Tell the AI to operate **only** from those two files and the autonomous loop (Read → Interpret → Act → Update).
3. Give a task; the AI will update workflow_state.md with plan, progress, and log.

This repo was split from **Service-Desk-Scripts**; see Documentation/REPO-SPLIT-PLAYBOOK.md there for the mapping.

