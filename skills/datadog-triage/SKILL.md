---
name: datadog-triage
description: 'Trigger: "triage this incident", "triage service X", "something is wrong in Datadog", "investigate this alert/monitor", "triage this Datadog URL". Default entry point: delegates to datadog-* sub-skills, writes one report to ops/datadog/triage/.'
license: Apache-2.0
metadata:
  family: datadog
  author: "BorjaIP"
  version: "1.0"
---

# Datadog Triage (Orchestrator)

## Activation Contract

Default entry point for broad triage: "triage `<incident-id>`/`<alert>`/`<monitor>`", "something is wrong with `<service>`", "what's happening in prod?", "investigate this alert", pager fires, or any pasted Datadog URL. Not for already-narrowed scope: logs-only → `datadog-logs-analyzer`; known-metric spike → `datadog-metrics-investigator`; APM-only → `datadog-service-health`; post-mortem drafting → manual, under `{{INCIDENTS_DIR}}`. Requires `plugin-datadog-datadog` (`search_datadog_incidents`, `get_datadog_incident`, `search_datadog_monitors`, `search_datadog_services`, `search_datadog_events`) plus all four sibling skills installed.

## Hard Rules

- Read-only against Datadog; every artefact lives exclusively under `{{DATADOG_TRIAGE_DIR}}/`.
- NEVER call `create_datadog_notebook`, `edit_datadog_notebook`, `upsert_datadog_dashboard`. Reading current state is fine (`get_datadog_dashboard`, `get_datadog_notebook`, `get_widget` on an existing widget, `search_datadog_*`, `aggregate_*`, other `get_datadog_*`) — reading is fine, producing new persistent Datadog artefacts is not.
- Preflight (Step 0, mandatory): restate to the user that a single Markdown report will be published, sub-skills publish their own, no notebooks/dashboards will be created. Refuse explicit notebook requests.
- State the investigation plan before executing it.
- Do not auto-promote to runbook/incident — suggest only; the Medha promotion hook lives in `datadog-report-publisher`, not here.
- Respect stop conditions: a hard-failure finding from the first sub-skill skips secondary sub-skills; note what was skipped and why.
- Sub-skill payloads use only the fields defined in `datadog-report-publisher`'s Inputs.
- A published master report is frozen: only `status:` and an appended Resolution/Promotion section may change (`../../docs/triage-architecture.md`).

## Decision Gates

| Situation | Sub-skills (in order) |
|-----------|------------------------|
| Incident, single service | `datadog-service-health` → `datadog-logs-analyzer` (same service) → `datadog-metrics-investigator` (if saturation flagged) |
| Metric-triggered alert | `datadog-metrics-investigator` → `datadog-service-health` (if metric maps to a service) |
| Log-triggered alert | `datadog-logs-analyzer` → `datadog-service-health` (if pattern maps to a service) |
| "Something is wrong with service X" | `datadog-service-health` → `datadog-logs-analyzer` |
| Freeform, multi-service incident | `datadog-service-health` in parallel per service, then `datadog-logs-analyzer` per service sequentially |

Master severity = `max()` of sub-skill severities, escalated one notch if `incident_id` is `active` SEV-1/2, or multiple sub-skills flag the same service. For a pasted URL, resolve via `references/url-based-triage.md` before picking a plan above.

## Execution Steps

1. Init the master audit trail; each sub-skill returns its own trail to merge at publication.
2. Resolve the entry point: `url` (parse via `references/url-based-triage.md`), `incident` (`get_datadog_incident`), `monitor` (`search_datadog_monitors`, classify APM/log/metric from the query), `service` (direct), `alert` (parse payload). Freeform ("prod is slow") → ask ONE question: service, metric/alert, incident, or log surge.
3. Define the plan from the Decision Gates table; state it in 3-5 bullets before executing so the user can correct scope first.
4. Execute: delegate to each sub-skill with its own structured inputs; parallel when scope-independent, sequential when scope-dependent. Capture each sub-skill's `markdown_path`, top finding, severity, curated `datadog_links`. Apply Hard Rules stop conditions.
5. Consolidate into the master findings payload: Executive Summary (verdict, likely root cause, mitigation, blast radius), Evidence (one row per sub-skill: MD wikilink + top finding), merged Timeline, Root Cause (consensus or named disagreement), deduplicated Recommendations (P1/P2/P3) plus orchestrator-level items, and a `Next Steps` checklist (P1 fixes, follow-up triages, runbook promotion on repeat, incident/post-mortem if `severity >= critical` or `incident_id` set, 3-6 deep-links to keep open).
6. Publish via `datadog-report-publisher`: `source_skill: datadog-triage`, consolidated scope, master findings, curated `datadog_links`, `related_artefacts` = each sub-skill's `markdown_path`.
7. Report to the user: verdict, primary cause, severity, master MD path, one line per sub-report, single most important next step.

## Output Contract

```
Verdict:       <healthy|degraded|broken|unknown>
Primary cause: <single sentence>
Severity:      <info|warn|error|critical>
Master MD:     <path>
Sub-reports:
  - <sub-skill-1>: <path> (<top finding>)
  - ...
Next step (most important): <top P1 action, or "promote to runbook" / "open incident">
```

Filename examples: `2026-04-21-incident-INC-1234-checkout-web.md`, `2026-04-21-triage-data-ai-studio-backend-staging.md`, `2026-04-21-triage-monitor-high-error-rate.md`. Publish even for "no findings" (`severity: info`, `status: open`). See `references/worked-examples.md` for six full worked examples and edge cases.

## References

- `../../docs/triage-architecture.md` — promotion pipeline, frozen-artefact rule.
- `../datadog-service-health/SKILL.md`, `../datadog-logs-analyzer/SKILL.md`, `../datadog-metrics-investigator/SKILL.md` — delegated sub-skills.
- `../datadog-report-publisher/SKILL.md` — final publication; owns the Medha promotion hook.
- `../create-runbook/SKILL.md` — manual promotion after >= 2 matching triages.
- `references/url-based-triage.md` — URL pattern → resolver table.
- `references/worked-examples.md` — six worked examples, edge cases, best practices.
