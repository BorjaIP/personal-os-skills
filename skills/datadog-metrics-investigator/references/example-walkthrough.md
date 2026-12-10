# Worked Example

User: "Why did `kubernetes.memory.usage` spike in the `data-prod` cluster around 14:00 today?"

Agent flow:

1. Resolve: `search_datadog_metrics(query="kubernetes.memory.usage")` → confirm exact name.
2. Context: `get_datadog_metric_context(metric="kubernetes.memory.usage")` → gauge, unit bytes, tags include `kube_deployment, pod_name, cluster`.
3. Time window: user said "around 14:00 today" → query 13:00-15:00 today vs 13:00-15:00 yesterday as baseline.
4. Queries (one `get_datadog_metric` call with multiple):
   - Overall: `avg:kubernetes.memory.usage{cluster:data-prod}`
   - Sliced: `avg:kubernetes.memory.usage{cluster:data-prod} by {kube_deployment}`
5. Build a metric-explorer URL for the overall query and one for the `by {kube_deployment}` slice; capture both for the Evidence table and the `datadog_links` header.
6. Find covering dashboards/monitors and add their URLs.
7. Search events for deploys in that window.
8. Build findings → publish (Markdown-only).

## Edge Cases

- **Metric name not found**: `search_datadog_metrics` returns nothing → stop, report to the user with suggestions from the top of the fuzzy search.
- **High cardinality group_by**: see `references/metric-explorer-urls.md` for the fallback.
- **Distribution metrics**: avg-of-distribution is usually not what you want; default to `p95:` and note in the report.
- **Cloud Cost**: remember `use_cloud_cost=true` on `get_datadog_metric_context`; these metrics have different aggregations (usually `sum` over time windows).

## Best Practices

1. Every query must state its aggregation explicitly — implicit aggregation is a common source of misreading data.
2. Baseline comparison is mandatory — one number is meaningless without a reference.
3. Top-N slicing early — an overall line hides the offender; slice by the highest-cardinality tag from metadata.
4. Reuse existing dashboards — link them in the report so the user can continue interactively.
5. Unit in every chart title / Evidence row — "CPU 0.85" is not interpretable; "CPU cores (avg) 0.85" is.
6. Every Evidence row has a clickable URL — metric explorer, dashboard, or monitor. No row should be a dead end.
7. Frozen artefact — a published triage note's evidence and analysis do not change; the only permitted edits are `status:` and a section appended at the bottom (Resolution, Promoted to runbook), per `../../docs/triage-architecture.md`. Follow-ups get new notes.
