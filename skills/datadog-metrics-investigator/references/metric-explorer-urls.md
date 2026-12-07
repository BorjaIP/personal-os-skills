# Metric-Explorer URL Recipe

For the 2-3 most informative queries, construct a metric-explorer URL the user can click from the MD:

```
https://app.datadoghq.com/metric/explorer?query=<urlencoded query>&from_ts=<window_start_ms>&to_ts=<window_end_ms>
```

URL-encode `:` (`%3A`), `{` (`%7B`), `}` (`%7D`), and spaces (`%20`). Example:

- Query: `max:kubernetes.memory.usage_pct{env:data-prod,kube_deployment:data-ai-mcp-data-fever-external} by {image_tag}`
- URL: `https://app.datadoghq.com/metric/explorer?query=max%3Akubernetes.memory.usage_pct%7Benv%3Adata-prod%2Ckube_deployment%3Adata-ai-mcp-data-fever-external%7D+by+%7Bimage_tag%7D`

These URLs go in the `Evidence` table and in the curated `datadog_links` header list. They render the live chart with one click — no widget needed.

If a covering dashboard already exists, prefer linking to the dashboard URL too — the user lands on a curated view rather than a raw explorer.

Per the skill's Hard Rules, never call `get_widget` / `validate_dashboard_widget` / `ask_widget_expert` / `get_widget_reference` here. The metric-explorer URL is the deliverable, not a Datadog widget.

## High-Cardinality Fallback

If `group_by` cardinality is high and the encoded query exceeds practical URL length, drop the `by {…}` clause from the link and keep the breakdown in the Evidence table as text — the link still opens the right starting point. Also cap high-cardinality group_bys to the top 10 with a `top(..., 10, 'max', 'desc')` formula and document the truncation.
