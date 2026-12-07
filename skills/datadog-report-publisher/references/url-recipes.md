# Datadog UI URL Recipes

Use these patterns when constructing deep-links from MCP data (the orchestrator and sub-skills should already have these from their own queries, but included here as a reference):

- **APM service**: `https://app.datadoghq.com/apm/services/<service>?env=<env>`
- **APM traces (filter)**: `https://app.datadoghq.com/apm/traces?query=<urlencoded>&historicalData=true`
- **APM single trace**: `https://app.datadoghq.com/apm/trace/<trace_id>`
- **Logs explorer**: `https://app.datadoghq.com/logs?query=<urlencoded>&from_ts=<ms>&to_ts=<ms>`
- **Logs Flex tier**: same with `&storage=flex_tier`
- **Logs patterns view**: same with `&viz=pattern&clustering_pattern_field_path=message`
- **Metric explorer**: `https://app.datadoghq.com/metric/explorer?query=<urlencoded metric query>`
- **Metric summary**: `https://app.datadoghq.com/metric/summary?metric=<metric_name>`
- **Dashboard**: `https://app.datadoghq.com/dashboard/<id>`
- **Monitor**: `https://app.datadoghq.com/monitors/<id>`
- **Event explorer**: `https://app.datadoghq.com/event/explorer?query=<urlencoded>`
- **Incident**: `https://app.datadoghq.com/incidents/<id>`

URL-encode values that contain `:`, spaces, `{` `}`, etc. (`%3A`, `%20`, `%7B`, `%7D`).

## Edge Cases

- **MCP tool fails mid-investigation**: write what you have, add a `## Publication Notes` section explaining what's missing.
- **User has no Obsidian configured**: the placeholder falls back to `./docs/datadog_analyses/triage/` relative to CWD. Warn once.
- **Caller didn't provide findings in the expected shape**: do NOT fabricate content. Ask the caller to re-emit findings in the contract shape.
- **Scope lacks service**: use `source_skill` as fallback in the scope_slug (e.g. `2026-04-21-logs-<resource>.md`).
- **Caller passes `notebook_cells` (or any Datadog write directive)**: silently drop the field, log in `## Publication Notes`, and emit only the MD. Do NOT call any Datadog write tool.

## Dependencies

Required: Obsidian vault configured via `install.sh --reconfigure` (optional; otherwise falls back to `./docs/...`).

Optional: `create-runbook` skill (for promotion suggestions after >= 2 related triages, in addition to the Medha hook).
