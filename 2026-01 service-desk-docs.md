---
type: project
status: active
project: service-desk-docs
owner: james
created: 07-02-2026
---

# Service Desk Docs

Runbooks, scripts, and scripted-actions (PowerShell, automation).

## Project notes

```dataview
TABLE file.link AS "Note", type, created
FROM "10 Projects/2026-01 service-desk-docs"
WHERE project = "service-desk-docs"
SORT created ASC
```

## Decisions

```dataview
LIST
FROM "10 Projects/2026-01 service-desk-docs"
WHERE contains(tags, "#kind/decision")
```
