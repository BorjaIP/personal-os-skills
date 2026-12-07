# Worked Examples

## Example 1 — Incident-driven

User: "Triage incident INC-1234"

1. `get_datadog_incident(id="INC-1234")` → title "checkout-web p99 spike", severity SEV-2, affected services `[checkout-web, payments-api]`, window last 30m.
2. Plan: parallel `datadog-service-health(service=checkout-web, ...)` and `datadog-service-health(service=payments-api, ...)`; then `datadog-logs-analyzer(service=checkout-web, ...)` if errors flagged; then `datadog-metrics-investigator` on infra saturation if flagged.
3. Execute plan.
4. Consolidate: both services degraded, payments-api is downstream origin (from checkout-web's trace drill-down), deploy of payments-api correlates with onset.
5. Publish master report → `2026-04-21-incident-INC-1234-checkout-web.md`.
6. Report to user + suggest rollback of payments-api.

## Example 2 — Service-driven

User: "End-to-end triage on `data-ai-studio-backend` in staging for the last 2h"

1. No incident; entry_point = service.
2. Plan: `datadog-service-health` → `datadog-logs-analyzer`.
3. Execute, consolidate, publish.
4. Filename: `2026-04-21-triage-data-ai-studio-backend-staging.md`.

## Example 3 — Monitor-driven

User: "The `Kubernetes prod memory high` monitor just fired, triage it"

1. `search_datadog_monitors(query="Kubernetes prod memory high")` → extract query `max:kubernetes.memory.usage{env:prod}` → metric-type monitor.
2. Plan: `datadog-metrics-investigator(metric=kubernetes.memory.usage, scope_filters={env:prod}, window=1h)` → if high in a specific deployment, `datadog-service-health` on that deployment's mapped service.
3. Consolidate, publish.

## Example 4 — Dashboard URL

User pastes: `https://app.datadoghq.com/dashboard/abc-123/checkout-overview?from_ts=...&to_ts=...`

1. Recognise `/dashboard/<id>` → `get_datadog_dashboard(id="abc-123")`.
2. List widgets; identify signal-rich ones (timeseries for latency, error rate, RPS).
3. For each signal widget, call `get_widget(dashboard_id="abc-123", widget_id=<wid>)` to pull current values + compare to baseline (via the widget's own query rerun with shifted time range).
4. Any widget regressing > 50% vs baseline → delegate to `datadog-metrics-investigator` for the offending metric. If the dashboard is scoped to a service, also run `datadog-service-health`.
5. Consolidate all findings, publish master Markdown report. The master MD links back to the original dashboard URL in its `Datadog deep-links` header so the reader can reopen the live widgets with one click.

## Example 5 — Metric explorer URL

User pastes: `https://app.datadoghq.com/metric/explorer?query=avg%3Akubernetes.cpu.usage.total%7Benv%3Aprod%7D%20by%20%7Bkube_deployment%7D&from_ts=...`

1. Recognise `/metric/explorer` → parse `query` param → `avg:kubernetes.cpu.usage.total{env:prod} by {kube_deployment}`.
2. Extract: metric=`kubernetes.cpu.usage.total`, filters=`{env:prod}`, group_by=`[kube_deployment]`.
3. Delegate directly to `datadog-metrics-investigator(metric="kubernetes.cpu.usage.total", scope_filters={env:"prod"}, group_by=["kube_deployment"], time_window=<from URL ts range>)`.
4. `datadog-metrics-investigator` runs its full flow and publishes. The orchestrator adds a master wrapper pointing to the child report.

## Example 6 — APM trace URL

User pastes: `https://app.datadoghq.com/apm/trace/1234abcd`

1. Recognise `/apm/trace/<id>` → `get_datadog_trace(trace_id="1234abcd", only_service_entry_spans=true)`.
2. Extract root service, env, and time window (trace start/end +/- 15m for context).
3. Delegate to `datadog-service-health(service=<root>, env=<env>, window=30m)` anchored on the trace.
4. Consolidate; master report includes the original trace deep link alongside the sub-skill's findings.

## Edge Cases

- **Multiple affected services in an incident**: run service-health in parallel; keep logs-analyzer sequential per service to avoid log-API throttling.
- **No sub-skill produces findings**: publish a master report with `severity: info` and `status: open` stating "no actionable evidence found; suggest extending the window or narrowing scope".
- **Sub-skill fails (MCP error)**: record the failure in the master report's `## Publication Notes`, continue with remaining sub-skills.
- **Scope is truly freeform** ("prod is slow"): do not guess. Ask the user to pick one narrowing dimension (service, metric, monitor) before starting.
- **User wants a dry-run of the plan**: state the plan and stop; do not execute.

## Best Practices

1. State the plan before executing — cheap sanity check that prevents wasted MCP calls.
2. Parallelise scope-independent sub-skills — triage latency matters.
3. Narrate the verdict, not a list of numbers — the executive summary must tell a story.
4. Always publish a master report, even for "no findings" — absence of evidence is itself an artefact.
5. Respect stop conditions — once the root cause is clear, stop; don't burn tokens on comprehensive-but-irrelevant deep dives.
6. Do not auto-promote to runbook / incident — suggest, let the human decide.
7. Merge audit trails faithfully — the consolidated trail is the single source of truth for reproducibility.

## Promotion Hints

After publication, check the vault for patterns: >= 2 triage notes with the same root-cause signature → suggest `create-runbook` with the relevant MD paths; `severity: critical` AND `incident_id` set → suggest drafting a post-mortem under `{{INCIDENTS_DIR}}/<YYYY-MM-DD>-<scope>.md`; observability gap flagged by >= 1 sub-skill → suggest creating a monitor. These are suggestions — the Medha task creation for the critical/repeat-pattern cases is handled by `datadog-report-publisher`'s own hook, not duplicated here. Never auto-execute promotion; require explicit user confirmation.
