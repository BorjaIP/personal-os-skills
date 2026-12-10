---
name: datadog-logs-analyzer
description: 'Trigger: "investigate logs for X", "what errors are there in service X", "find log pattern Y", "aggregate logs by Z", "top errors in staging/prod". Also a sub-step of incident or service-health triage. Read-only; report goes to ops/datadog/triage/.'
license: Apache-2.0
metadata:
  family: datadog
  author: "BorjaIP"
  version: "1.0"
---

# Datadog Logs Analyzer

## Activation Contract

Load for log-pattern investigation: "investigate logs for X", "what errors in service X", "find log pattern Y", "aggregate logs by Z", "top errors in staging/prod", or as the logs-scoped step of `datadog-triage` / a follow-up to `datadog-service-health`. Do NOT use for APM trace investigation (`datadog-service-health`) or metric spikes (`datadog-metrics-investigator`). Requires Datadog MCP server `plugin-datadog-datadog` (`search_datadog_logs`, `analyze_datadog_logs`) and the `datadog-report-publisher` skill installed.

## Hard Rules

- Read-only against Datadog. All output lives exclusively under `{{DATADOG_TRIAGE_DIR}}/`; Datadog itself is never written to.
- NEVER call `create_datadog_notebook`, `edit_datadog_notebook`, `upsert_datadog_dashboard`, `get_widget`, `validate_dashboard_widget`, `ask_widget_expert`, `get_widget_reference`. Construct the equivalent Logs Explorer URL instead and put it in the Evidence table.
- Patterns before aggregates before raw: cluster first (`use_log_patterns=true`), aggregate second, pull raw lines last — avoid pulling thousands of raw lines.
- State every DDSQL query verbatim in the audit trail; see `references/ddsql-guide.md` for syntax rules and starter queries.
- Redact PII, tokens, and internal IDs from any log excerpt before it reaches the report.
- A published triage note is frozen: only `status:` and an appended Resolution/Promotion section may change afterward (`../../docs/triage-architecture.md`).

## Decision Gates

| Severity | Trigger |
|----------|---------|
| `critical` | Dominant error pattern in prod surging > 10x baseline or causing user-facing failures |
| `error` | Clear error pattern with non-trivial volume in prod, or surge in staging |
| `warn` | Non-dominant warnings, or healthy-but-noisy logs worth trimming |
| `info` | Scheduled logs review, nothing alarming found |

## Execution Steps

1. Init an audit trail: timestamp, tool, args summary, purpose for every MCP call.
2. Collect inputs: `scope` (service+env, or free-text query), `time_window` (default `1h`), `focus` (default `errors`), `incident_id` (optional). Ask only for what's missing.
3. Pattern discovery: `search_datadog_logs(use_log_patterns=true)` over the scope/window; capture the top 10 patterns, mark any pattern > 30% of volume as dominant. Skip to step 5 if the user already named a specific pattern.
4. Attribute discovery: for the top 2-3 patterns, `search_datadog_logs` with `extra_fields` to find candidate `@attributes` for aggregation.
5. Aggregate with `analyze_datadog_logs` DDSQL (counts by status/time, top offenders by endpoint/tenant, timeline of the dominant pattern) — see `references/ddsql-guide.md` for syntax and starter queries; declare any `@attr` used as `extra_columns`.
6. Pull 3-5 raw representative lines per dominant pattern for evidence; redact sensitive fields.
7. If the scope includes a service, run a quick `aggregate_spans` Golden-Signals check; if the surge correlates, suggest `datadog-service-health` as a follow-up.
8. Build the findings payload (Output Contract) and delegate to `datadog-report-publisher`.

## Output Contract

Publisher payload: `scope {service, env, resource: dominant-pattern-slug, severity, incident_id}`; `findings` with Executive Summary, Evidence table (pattern → count → share → representative message → clickable Logs Explorer deep-link), Timeline, Root Cause, Recommendations (P1/P2/P3), Query Audit Trail (DDSQL verbatim); `datadog_links`: 3-6 curated URLs (main query, patterns view, Flex tier, related dashboard/monitor). Filename from publisher: `<YYYY-MM-DD>-<service>-<env>-<pattern-slug>.md` or `<YYYY-MM-DD>-logs-<pattern-slug>.md` when no service scope. See `references/example-walkthrough.md` for a full worked example and edge cases.

## References

- `../../docs/triage-architecture.md` — promotion pipeline and frozen-artefact rule.
- `../datadog-service-health/SKILL.md` — APM correlation follow-up.
- `../datadog-metrics-investigator/SKILL.md` — metric-spike investigation.
- `../datadog-report-publisher/SKILL.md` — final publication, filename and template contract.
- `references/ddsql-guide.md` — DDSQL syntax rules and starter aggregation queries.
- `references/example-walkthrough.md` — worked example, edge cases, best practices.
