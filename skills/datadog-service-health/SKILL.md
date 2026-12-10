---
name: datadog-service-health
description: 'Trigger: "check the health of service X", "is service X degraded?", "investigate latency / errors in service X", "APM triage for service X", or as a sub-step of incident triage. Read-only; writes a report to ops/datadog/triage/.'
license: Apache-2.0
metadata:
  family: datadog
  author: "BorjaIP"
  version: "1.0"
---

# Datadog Service Health

## Activation Contract

Load for APM-centric service health checks: "check the health of `<service>`", "is `<service>` degraded?", "latency spike on `<service>`", "error rate for `<service>`", "APM triage for `<service>`", or as the service-scoped step of `datadog-triage`. Not for raw log exploration (`datadog-logs-analyzer`), ad-hoc metric spikes unrelated to a service (`datadog-metrics-investigator`), or post-mortem authoring (manual, under `{{INCIDENTS_DIR}}`). Requires `plugin-datadog-datadog` (`search_datadog_services`, `search_datadog_service_dependencies`, `aggregate_spans`, `search_datadog_spans`, `get_datadog_trace`, `search_datadog_monitors`, `search_datadog_events`) and `datadog-report-publisher` installed.

## Hard Rules

- Read-only against Datadog; all output lives exclusively under `{{DATADOG_TRIAGE_DIR}}/`.
- NEVER call `create_datadog_notebook`, `edit_datadog_notebook`, `upsert_datadog_dashboard`, `get_widget`, `validate_dashboard_widget`, `ask_widget_expert`, `get_widget_reference`. Use the equivalent Datadog UI URL in the Evidence table instead.
- Baseline comparison is non-negotiable — "p95 is 500ms" means nothing without a reference.
- Always drill one level: aggregate → top offender → one raw span → one full trace.
- Flag monitor gaps: if the regression had to be found manually, name it in Recommendations.
- If the service is not found or has no traces in `env`/window, stop and report; do not fabricate data.
- A published triage note is frozen: only `status:` and an appended Resolution/Promotion section may change (`../../docs/triage-architecture.md`).

## Decision Gates

| Severity | Trigger |
|----------|---------|
| `critical` | Error rate > 5% for > 5m in prod, OR p99 > 3x baseline, OR `incident_id` set with SEV-1/2 |
| `error` | Error rate > 1% in prod OR > 5% in staging, OR p95 > 2x baseline |
| `warn` | Noticeable regression (> 50% on any golden signal) but within SLO |
| `info` | Service healthy; report is a routine check |

| Golden Signal | Aggregation | Group by | Purpose |
|----------------|-------------|----------|---------|
| Throughput | `count` over time | (none) | Baseline traffic shape |
| Error rate | `count` of `status:error` / `count` total | `resource_name` | Which endpoints fail |
| Latency p95 | `p95(duration)` over time | `resource_name` | Slow endpoints |
| Latency p99 | `p99(duration)` | `resource_name` | Tail latency |
| Errors by code | `count` of `status:error` | `http.status_code` | 4xx vs 5xx |
| Errors by downstream | `count` of `status:error` | `peer.service` | Upstream offenders |

## Execution Steps

1. Init an audit trail (tool, args summary, purpose, timestamp per call).
2. Resolve the service: `search_datadog_services(query=<service>)` — confirm exact name, team, and that `env:<env>` has recent traces.
3. Golden Signals: `aggregate_spans` per Decision Gates row (filter `service:<service> env:<env>`), vs `baseline_window`; flag >50% moves as "significant regression".
4. Error spans: for the top 2-3 offending resources, `search_datadog_spans` (`status:error resource_name:<offender>`, limit 5, `error.message`/`error.stack`/`http.status_code`/`peer.service`); capture distinct error messages and one canonical `trace_id`.
5. Drill the canonical trace: `get_datadog_trace(trace_id, only_service_entry_spans=true)` — deep-link, true downstream failure origin, latency breakdown.
6. Dependency graph: `search_datadog_service_dependencies(service)`, render a small Mermaid diagram (template in `references/example-walkthrough.md`); cross-reference any downstream flagged in step 5.
7. Monitor coverage: `search_datadog_monitors(query="service:<service>")` — status/type/coverage of the regressing signal; flag the gap if uncovered.
8. Recent events: `search_datadog_events` extended to 24h back — correlate deploys/config changes with the regression onset.
9. Build the findings payload (Output Contract) and delegate to `datadog-report-publisher`.

## Output Contract

Publisher payload: `scope {service, env, project: team, resource: top-offending-resource, severity, incident_id}`; `findings` with Executive Summary (verdict, offending resource(s), cause class, deploy correlation), Evidence (every row from steps 3-8, each with a clickable Datadog Link), Timeline, Root Cause, Recommendations (P1/P2/P3), Query Audit Trail; `datadog_links`: 3-6 curated URLs (APM service page, failing-traces query, canonical trace deep-link, dashboard/monitor). Filename example: `2026-04-21-data-ai-studio-backend-staging.md`. 3-line summary to the user (`Verdict:`/`Top issue:`/`Report:`). See `references/example-walkthrough.md` for a worked example and edge cases.

## References

- `../../docs/triage-architecture.md` — promotion pipeline and frozen-artefact rule.
- `../datadog-logs-analyzer/SKILL.md` — log-scoped follow-up.
- `../datadog-metrics-investigator/SKILL.md` — infra-metric follow-up when saturation is flagged.
- `../datadog-report-publisher/SKILL.md` — final publication, filename and template contract.
- `references/example-walkthrough.md` — worked example, edge cases, best practices.
