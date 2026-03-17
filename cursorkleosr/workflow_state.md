# Workflow State

## State
Phase: ANALYZE
Status: READY
Current Task: Repository setup
Last Updated: 2026-02-07

## Plan
1. (Not started)

## Rules

**Autonomous loop:** Read this file and project_config.md → Interpret what applies → Act (edit, run lint/test) → Update this file (state, plan, log) → Repeat.

**Phases:** ANALYZE → BLUEPRINT → CONSTRUCT → VALIDATE.
- **ANALYZE:** Understand scope and constraints; identify root problem and requirements before implementing.
- **BLUEPRINT:** Write a step-by-step plan in ## Plan; set Status = NEEDS_PLAN_APPROVAL; get user approval before CONSTRUCT.
- **CONSTRUCT:** Follow the approved plan strictly; produce complete, working output; no TODOs or placeholders.
- **VALIDATE:** Verify behaviour, edge cases, and errors; log outcomes.

**Conventions (from project_config and workspace rules):**
- Always read cursorkleosr/project_config.md before planning.
- Use minimum viable change; justify any scope beyond the immediate need.
- Handle edge cases and errors proactively; validate inputs and failure paths.
- Keep scripts simple; avoid over-engineering and excess logging.
- Do not commit secrets; use templates or secure storage.
- Log actions and outcomes concisely in ## Log.

## Log
- 2026-02-07: Initialized workflow_state.md; README and cursorkleosr updated per KleoSr guide.
