# URL-Based Triage

When the user pastes a Datadog URL, recognise it by its path prefix and resolve it to a concrete scope. Common URL shapes (domain is `app.datadoghq.com` or `app.datadoghq.eu` — treat both identically):

| URL pattern | Meaning | Resolver |
|-------------|---------|----------|
| `/dashboard/<id>` or `/dashboard/<id>/<slug>` | Dashboard | `get_datadog_dashboard(id=<id>)` → list its widgets → pick the 1-3 most signal-rich widgets, render each via `get_widget(dashboard_id, widget_id)` to pull current data → summarise into findings. If any widget shows a regression → delegate to `datadog-metrics-investigator` for the offending metric. |
| `/dashboard/<id>/...?fullscreen_widget=<widget_id>` | Dashboard widget zoom | Same as dashboard, but start with the focused widget only (`get_widget(dashboard_id=<id>, widget_id=<widget_id>)`) and expand scope only if regression is found. |
| `/s/<share_token>` | Share link (usually a widget) | `get_widget(url=<full URL>)` — this tool accepts share URLs directly and resolves the data. |
| `/monitors/<id>` | Monitor | Set `entry_point = monitor`; call `search_datadog_monitors(query="id:<id>")` or pass the id to the monitor resolver. |
| `/monitors/manage?...` (filters) | Monitor list view | Ask the user which specific monitor; do NOT triage an entire list. |
| `/metric/explorer?...&query=<expr>` | Metric explorer | Parse `query` param (e.g. `avg:foo.bar{env:prod} by {host}`). Extract metric name + filters + group_by. Set `entry_point = metric` and delegate to `datadog-metrics-investigator`. |
| `/metric/summary?metric=<name>` | Metric summary | Delegate to `datadog-metrics-investigator` with `metric=<name>`. |
| `/incidents/<id>` | Incident | Set `entry_point = incident` and use `<id>`. |
| `/apm/services/<service>?env=<env>` | APM service view | Set `entry_point = service` with `<service>` + `<env>`. Delegate to `datadog-service-health`. |
| `/apm/trace/<trace_id>` | APM trace | `get_datadog_trace(trace_id=<trace_id>)` → extract the root service + env → set `entry_point = service` and run `datadog-service-health` anchored on the trace's time window. |
| `/logs?query=<expr>` or `/logs/livetail?query=<expr>` | Log explorer | Parse `query`. Extract `service:` / `env:` tokens if present. Delegate to `datadog-logs-analyzer` with that query and (if present) service/env scope. |
| `/notebook/<id>` | Existing notebook | `get_datadog_notebook(id=<id>)` — read its content. The triage suite never writes to Datadog. Read the notebook and use its queries as a starting scope; if its title starts with `[triage]` it is an earlier triage artefact, ignore it and start fresh. Do NOT call `edit_datadog_notebook`. |

## URL Resolution Steps

1. Strip the domain; keep only the path + query string.
2. Match against the table above (first hit wins).
3. Extract required params (id, trace_id, metric name, service name, env).
4. If the URL type isn't recognised → state what you saw and ask the user to narrow (do not guess).
5. Announce the resolution: "I read this as a `<type>` URL pointing to `<id/metric/service>`. Plan: …". Let the user correct before delegating.
6. Fall through to the matching resolver in Execution Steps (incident / monitor / service / metric / log / trace) or directly invoke the sub-skill if it's a single-facet URL (metric explorer, log explorer, APM trace).
