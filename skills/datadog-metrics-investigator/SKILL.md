---
name: datadog-metrics-investigator
description: 'Trigger: "investigate metric X spike", "why did Y metric change", "analyse Z metric by tag", "is metric W healthy", saturation, capacity or Cloud Cost metrics. Also the metrics step of incident triage. Read-only; report goes to ops/datadog/triage/.'
license: Apache-2.0
metadata:
  family: datadog
  author: "BorjaIP"
  version: "1.0"
---

# Datadog Metrics Investigator

## Activation Contract

Load for metric-centric investigation: "why did `<metric>` spike at `<time>`?", "investigate `<metric>` in staging/prod", "break down `<metric>` by `<tag>`", capacity/saturation checks, Cloud Cost metrics, or as the metrics-scoped step of `datadog-triage`. Do NOT use for APM latency/error tied to a specific service (`datadog-service-health`), log-pattern investigation (`datadog-logs-analyzer`), or building permanent dashboards (human-only work). Requires Datadog MCP server `plugin-datadog-datadog` (`search_datadog_metrics`, `get_datadog_metric_context`, `get_datadog_metric`, `search_datadog_dashboards`, `search_datadog_monitors`) and the `datadog-report-publisher` skill installed.

## Hard Rules

- Read-only against Datadog. All output lives exclusively under `{{DATADOG_TRIAGE_DIR}}/`; Datadog itself is never written to.
- NEVER call `create_datadog_notebook`, `edit_datadog_notebook`, `upsert_datadog_dashboard`, `get_widget`, `validate_dashboard_widget`, `ask_widget_expert`, `get_widget_reference`. Construct a metric-explorer URL instead (see `references/metric-explorer-urls.md`) and put it in the Evidence table.
- Every query states its aggregation explicitly (`avg:` / `sum:` / `p95:`); implicit aggregation is a common source of misreading data.
- Baseline comparison is mandatory — one number is meaningless without a reference window.
- Reuse existing dashboards/monitors found via `search_datadog_dashboards`/`search_datadog_monitors` instead of re-inventing them.
- A published triage note is frozen: only `status:` and an appended Resolution/Promotion section may change afterward (`../../docs/triage-architecture.md`).

## Decision Gates

| Severity | Trigger |
|----------|---------|
| `critical` | Prod saturation metric > 95% for > 10m, OR tied to a SEV-1/2 incident, OR > 5x baseline with user impact |
| `error` | > 2x baseline in prod or > 5x in staging, or crossing a known SLO threshold |
| `warn` | > 50% deviation from baseline but within healthy operating range |
| `info` | Metric inspected as routine check; no regression |

| Metric type | Default aggregation |
|-------------|----------------------|
| gauge | `avg` (or `max` for saturation) |
| count | `sum` |
| rate | `avg` |
| distribution | `p95` (`p99` for tail analysis) |

## Execution Steps

1. Init an audit trail with every MCP call and every DD query expression verbatim.
2. Resolve the metric: if fuzzy, `search_datadog_metrics(query=<hint>)` and confirm the exact name with the user if ambiguous.
3. `get_datadog_metric_context(metric, use_cloud_cost=<bool if Cloud Cost>)` — record type, unit, tags, integration/source, related dashboards/monitors; pick the default aggregation from the Decision Gates table.
4. Query timeseries with `get_datadog_metric` in one call: overall line, sliced by the primary `group_by` tag, plus the same expressions for the `baseline_window`. Compute delta/% change; flag > 50% as "significant", > 100% as "major" (severity itself comes from the Decision Gates table, not these flags).
5. Build a metric-explorer deep-link for the 2-3 most informative queries — see `references/metric-explorer-urls.md` for the URL recipe and encoding rules.
6. `search_datadog_dashboards` / `search_datadog_monitors` for the metric; log monitor coverage gaps as P2.
7. If the metric is service-scoped, `search_datadog_services` and suggest `datadog-service-health` as a follow-up.
8. Build the findings payload (Output Contract) and delegate to `datadog-report-publisher`.

## Output Contract

Publisher payload: `scope {env, service (if single), resource: metric-name, severity, incident_id}`; `findings` with Executive Summary, Evidence table (query expression → current value → baseline value → delta % → clickable metric-explorer/dashboard URL), Timeline (regression onset + correlated events), Root Cause, Recommendations (P1/P2/P3), Query Audit Trail (every query verbatim); `datadog_links`: 3-6 curated URLs (dominant query, by-`group_by` breakdown, covering dashboard/monitor). Filename example: `2026-04-21-metric-kubernetes-cpu-usage-total-staging.md`. See `references/example-walkthrough.md` for a full worked example and edge cases.

## References

- `../../docs/triage-architecture.md` — promotion pipeline and frozen-artefact rule.
- `../datadog-service-health/SKILL.md` — service-scoped follow-up.
- `../datadog-logs-analyzer/SKILL.md` — log-pattern investigation.
- `../datadog-report-publisher/SKILL.md` — final publication, filename and template contract.
- `references/metric-explorer-urls.md` — URL recipe, encoding rules, high-cardinality fallback.
- `references/example-walkthrough.md` — worked example, edge cases, best practices.
