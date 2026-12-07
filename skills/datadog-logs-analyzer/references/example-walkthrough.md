# Worked Example

User: "Find the top error patterns in `data-ai-mcp-business-ops` in staging over the last 4 hours"

Agent flow:

1. Confirm: `service=data-ai-mcp-business-ops`, `env=staging`, `time_window=4h`, `focus=errors`.
2. Step 1: pattern discovery → top 10 patterns.
3. Step 2: attribute discovery on top 3 → find `@http.status_code`, `@error.type`.
4. Step 3: aggregate by `@error.type` and by time bucket.
5. Step 4: grab 3 raw representative lines (redact PII).
6. Step 5: quick APM correlation → p95 also spiked? If yes, suggest `datadog-service-health`.
7. Step 6: build findings payload.
8. Step 7: publish.

Output filename example: `2026-04-21-data-ai-mcp-business-ops-staging-timeout-pattern.md`.

## Edge Cases

- **DDSQL timeout**: shorten `time_window` or tighten the `query` filter (e.g. add `status:error`). Retry once; if it still fails, report verbatim and fall back to `search_datadog_logs` with a smaller limit.
- **No logs match**: verify the service name and env, then report "no matching logs" without guessing.
- **Attribute not found**: discovered via `extra_fields` but missing in `analyze_datadog_logs`? You likely forgot `extra_columns=[...]`. Add the attribute there.
- **Logs are huge and raw sampling is slow**: prefer pattern mode first to cluster, then aggregate; avoid pulling thousands of raw lines.
- **PII leakage risk**: if patterns include emails, tokens, or customer IDs, redact them in the MD before publishing.

## Best Practices

1. Patterns before aggregates before raw — clustering first and aggregating second avoids pulling thousands of raw lines.
2. Always state the DDSQL verbatim in the audit trail — future-you must be able to paste-and-run it.
3. Correlate with APM — log surges without a matching APM regression are often noisy info-logs, not real incidents.
4. Redact PII, tokens and internal IDs — logs are a common source of secret leakage into reports.
5. Suggest log-based monitors when you had to find a surge manually.
6. Frozen artefact — a published triage note's evidence and analysis do not change; the only permitted edits are `status:` and a section appended at the bottom (Resolution, Promoted to runbook), per `../../docs/triage-architecture.md`. Write a follow-up note and cross-link if new evidence appears.
