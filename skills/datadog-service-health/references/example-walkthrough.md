# Worked Example

User: "Check the health of `data-ai-studio-backend` in staging for the last hour"

Agent flow:

1. Confirm inputs: `service=data-ai-studio-backend`, `env=staging`, `time_window=1h`.
2. `search_datadog_services(query="data-ai-studio-backend")` → confirm exact name and team.
3. Run the golden signals aggregations.
4. If any regressed: inspect error spans, drill into a trace, check dependencies, monitors, and deploy events.
5. Build the findings payload.
6. Delegate to `datadog-report-publisher`.
7. Return verdict + links to the user.

Example filename produced: `2026-04-21-data-ai-studio-backend-staging.md`.

## Edge Cases

- **No traces for service in env**: the service may not be instrumented in that env. Report clearly and suggest instrumentation follow-up.
- **Window too short (< 5m)**: p95/p99 will be noisy. Warn the user and extend to at least 15m for stable percentiles.
- **Service name ambiguity**: always confirm the exact DD service name via `search_datadog_services` before proceeding.
- **High-traffic service**: queries may timeout; reduce the window or add more selective filters (by resource_name).

## Mermaid Dependency Graph Template (referenced from SKILL.md Step 6)

```mermaid
graph LR
  A[<service>] --> B[downstream-1]
  A --> C[downstream-2]
  D[upstream-caller] --> A
```

## Best Practices

1. Baseline comparison is non-negotiable — "p95 is 500ms" means nothing without knowing it was 120ms an hour ago.
2. Always drill one level: aggregate → top offender → one raw span → one full trace. Do not stop at aggregates.
3. Correlate with deploys — check for deploy and config-change events at the regression onset.
4. Monitor gap flagging — if we had to find the regression manually, there's an observability gap worth naming.
5. Frozen artefact — once published, a triage note's evidence and analysis do not change; the only permitted edits are `status:` and a section appended at the bottom (Resolution, Promoted to runbook), per `../../docs/triage-architecture.md`. If new evidence arrives, create a follow-up triage note and cross-link.
