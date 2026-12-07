# DDSQL Primer

`analyze_datadog_logs` runs DDSQL (a PostgreSQL subset) against a virtual `logs` table filtered by the supplied search `query`. Key rules:

- **Every non-aggregated SELECT column must appear in GROUP BY.**
- **SELECT aliases cannot be reused in WHERE / GROUP BY / HAVING.** Repeat the full expression:
  - Correct: `GROUP BY DATE_TRUNC('hour', timestamp)`
  - Wrong: `SELECT DATE_TRUNC('hour', timestamp) AS hour ... GROUP BY hour`
- **Columns with special characters** (e.g. custom attributes `@user.id`) must be quoted: `"@user.id"`.
- **Custom attributes must be declared as `extra_columns`** — discover them first via `search_datadog_logs` with `extra_fields`.
- Unsupported constructs: `ANY()`, `->>` (use `->` + casts), `QUALIFY`, `information_schema`, `current_timestamp`. Use explicit `now() - interval '1 hour'` style instead.
- If a query times out, shorten the time range or add more restrictive filters in `query`.

## Starter Aggregation Queries

**Counts by status over time:**

```sql
SELECT
  DATE_TRUNC('minute', timestamp) AS bucket,
  status,
  count(*) AS n
FROM logs
GROUP BY DATE_TRUNC('minute', timestamp), status
ORDER BY bucket
```

Via: `analyze_datadog_logs(query="service:<service> env:<env>", sql=<above>, time_window=<window>)`.

**Top offenders by endpoint:**

```sql
SELECT
  "@http.path" AS path,
  count(*) AS errors
FROM logs
GROUP BY "@http.path"
ORDER BY errors DESC
LIMIT 20
```

**Error rate by customer / tenant:**

```sql
SELECT
  "@user.id" AS user_id,
  count(*) AS errors
FROM logs
GROUP BY "@user.id"
HAVING count(*) > 10
ORDER BY errors DESC
LIMIT 20
```

**Timeline of the dominant pattern:**

```sql
SELECT
  DATE_TRUNC('minute', timestamp) AS bucket,
  count(*) AS n
FROM logs
GROUP BY DATE_TRUNC('minute', timestamp)
ORDER BY bucket
```

With `query="service:<service> env:<env> \"<dominant pattern>\""` as the filter.

**Declare any `@` attributes used as `extra_columns`** in the `analyze_datadog_logs` call; otherwise the column will not resolve.
