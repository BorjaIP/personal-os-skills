---
name: datadog-report-publisher
description: 'Trigger: final step of any Datadog triage skill (triage, service-health, logs-analyzer, metrics-investigator). Publishes the finding as Markdown in ops/datadog/triage/ with live Datadog deep-links; never writes to Datadog.'
license: Apache-2.0
metadata:
  family: datadog
  author: "BorjaIP"
  version: "1.0"
---

# Datadog Report Publisher

## Activation Contract

Load only when another Datadog skill (`datadog-triage`, `datadog-service-health`, `datadog-logs-analyzer`, `datadog-metrics-investigator`) delegates its final step with a structured payload (Output Contract). This is a publisher, not an investigator — never invoke it directly for primary analysis. Requires no MCP tool to publish; only writes a Markdown file. Sole Medha-integration choke point for the Datadog suite: the other four skills never call `medha_add` themselves, they delegate here.

## Hard Rules

- Read-only against Datadog; all output of the triage suite lives exclusively under `{{DATADOG_TRIAGE_DIR}}/`.
- NEVER call `create_datadog_notebook`, `edit_datadog_notebook` (except an out-of-band user-requested cleanup, never as part of publication), `upsert_datadog_dashboard`, `get_widget`, `validate_dashboard_widget`, `ask_widget_expert`, `get_widget_reference`.
- If a caller explicitly asks to publish to Datadog / create a notebook / embed widgets: refuse, state Markdown-only, produce the MD anyway.
- Never put `[[wikilinks]]` inside YAML frontmatter — they break Dataview in this vault; wikilinks live only in `## Related`.
- A published triage note is frozen: only `status:` and an appended Resolution/Promotion section may change (`../../docs/triage-architecture.md`).
- Redact secrets, tokens, and customer PII before they reach the MD.
- Mandatory Medha hook: when a Decision Gates trigger fires, actually call `medha_add` — do not stop at printing a Promotion Hint.

## Decision Gates

Preflight: scan the caller's payload before writing anything.

| Payload signal | Action |
|-----------------|--------|
| `notebook_cells`, `notebook_url`, `notebook_status`, `widget_definition`, `widget_cells`, or any field implying a Datadog write | Drop the field, log it under `## Publication Notes` ("Caller passed `<field>`; ignored per skill constraints"), emit only the Markdown artefact. Do not warn the caller. |
| No such fields | Continue normally. |

Medha hook — evaluate after the MD is written:

| Trigger | Action |
|---------|--------|
| `severity: critical` AND `incident_id` is set | Call `medha_add(owner="me", title=<short incident summary>, description=<markdown_path> + scope)`. Also suggest the post-mortem under `{{INCIDENTS_DIR}}` in the Promotion Hint text. |
| Same `service` + similar `resource`/symptom found in >= 2 existing notes under `{{DATADOG_TRIAGE_DIR}}` | Call `medha_add(owner="me", title=<pattern summary>, description=<markdown_path> + related note paths)`. Still print the human-readable Promotion Hint; do not rely on the hint alone. |
| Neither condition | No `medha_add` call; print a Promotion Hint only if a related note exists. |

## Execution Steps

1. Preflight per the Decision Gates table.
2. Resolve the output directory: `{{DATADOG_TRIAGE_DIR}}`; fall back once to `./docs/datadog_analyses/triage/` with a warning if unsubstituted; `mkdir -p` it.
3. Derive the filename (`<YYYY-MM-DD>-<scope_slug>.md`; priority `incident_id` → `service` → `source_skill`; append `-HHMM` on a same-day collision). See `references/md-template.md` for scope_slug examples.
4. Write the Markdown artefact using `references/md-template.md`, filling every section from the caller's `findings`.
5. Embed `datadog_links` under `**Severity:**` in the header; if none passed, mine the Evidence table for 3-6 URLs (`references/url-recipes.md`).
6. Evaluate the Medha Decision Gates table; call `medha_add` when a trigger fires, then still print the human Promotion Hint (search `{{DATADOG_TRIAGE_DIR}}` for a related note, suggest `create-runbook` if found).
7. Return `{"markdown_path": "<absolute path>"}` and print a 2-line summary (`Published:`/`MD:`).

## Output Contract

Caller-facing return: `{"markdown_path": "<absolute path>"}` plus the 2-line `Published:`/`MD:` summary. The MD itself follows the frontmatter + body skeleton in `references/md-template.md` exactly (title, scope, severity, deep-links, Executive Summary, Evidence, Timeline, Root Cause, Recommendations P1-P3, Query Audit Trail, Next Steps, Related). If the caller's payload shape doesn't match the expected contract, do not fabricate content — ask the caller to re-emit `findings` in the contract shape.

## References

- `../_shared/medha-call-convention.md` — shared `medha_add` invocation shape (owner/title/description).
- `../../docs/triage-architecture.md` — ops/ folder taxonomy, frontmatter contract, promotion pipeline.
- `../datadog-triage/SKILL.md`, `../datadog-service-health/SKILL.md`, `../datadog-logs-analyzer/SKILL.md`, `../datadog-metrics-investigator/SKILL.md` — the four callers of this publisher.
- `../create-runbook/SKILL.md` — promotion target when a pattern repeats >= 2 times.
- `references/md-template.md` — full frontmatter + body skeleton, filename/scope_slug examples.
- `references/url-recipes.md` — Datadog UI URL construction patterns per surface (APM, logs, metrics, dashboards, monitors, incidents).
