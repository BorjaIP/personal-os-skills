# Medha call convention

Shared invocation shape used by every skill that calls `medha_add` (`k8s-error-analyzer`,
`k8s-optimizer-cost`, `create-runbook`, `datadog-report-publisher`, `second-opinion`, `meet`).
This documents the call shape only — each skill's trigger predicate (when it calls) stays its
own, genuinely different rule; this file does not change or merge those.

- `owner="me"` always.
- `title`: a short imperative summary of the finding/action (e.g. "Bump memory request for
  payments-worker", not a restatement of the whole finding).
- `description`: must embed the artifact's path/location (report, runbook, triage note) plus the
  specific evidence that triggered the call — the exact row, action item, or finding text, not a
  generic reference to "see report".
