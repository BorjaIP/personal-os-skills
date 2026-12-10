---
name: k8s-optimizer-cost
description: 'Trigger: optimize cost, reduce waste, right-size pods/jobs, over/under-provisioning, requests/limits vs actual usage, namespace cost-savings report. Uses 7-day Datadog metrics and policy-driven recommendations.'
license: Apache-2.0
metadata:
  family: kubernetes
  author: "BorjaIP"
  version: "2.0"
---

## Activation Contract

Load when the user asks to optimize Kubernetes namespace cost, right-size workloads, review requests/limits vs 7-day usage, tune HPA/KEDA thresholds, or produce a cost/savings report. Cost counterpart of `k8s-error-analyzer`: same namespace+selector input, same audit-trail and report contract.

## Hard Rules

- Read-only against the cluster: emit `kubectl patch`/`set resources` snippets, never apply them.
- Require `kubectl` configured and the `plugin-datadog-datadog` MCP server; discover its tool names from its own descriptors, never guess. If the MCP is missing and the user declines setup, degrade to snapshot-only (`kubectl top`), mark the report `severity: warn`, `lookback: snapshot`.
- Clamp every recommendation to the namespace's `LimitRange`/`ResourceQuota`; mark clamped rows `Limited by Rule`.
- Never copy env var values, secrets, or credential-looking paths into the report; redact.
- Log every `kubectl` command and Datadog MCP call to the Command Audit Trail.
- After saving the report, call `medha_add` with `owner::me` for every Priority-1 recommendation and every Risk Mitigation row, one task per item, title = patch summary, description = report path + row reference.

## Decision Gates

Policy multipliers (`p`=percentile observed over `lookback`, default `Balanced`/`7d`):

| Policy | CPU request | CPU limit | Mem request | Mem limit |
|---|---|---|---|---|
| MaxSavings | p90×1.05 | p99×1.15 | p90×1.10 | p99×1.20 |
| Balanced | p95×1.15 | p99×1.25 | p95×1.20 | p99×1.30 |
| ExtraHeadroom | p99×1.20 | p99.9×1.40 | p99×1.25 | p99.9×1.50 |
| MaxHeadroom | p99.9×1.30 | max×1.50 | p99.9×1.35 | max×1.60 |

Round CPU up to `5m`, memory up to `16Mi`; floor `10m`/`32Mi`; never `0`.

| Risk signal | Override |
|---|---|
| ≥1 OOMKilled event | bump to ≥ExtraHeadroom (memory); mark `risk mitigation (memory)` |
| `throttled_ratio > 0.05` | bump to ≥ExtraHeadroom (CPU); mark `risk mitigation (cpu)` |
| No limits, no OOM/throttle | keep unset; flag in Priority 3 |

| Class | Rule |
|---|---|
| Waste | recommended < current × 0.80 |
| Risk | recommended > current AND OOM/throttle/high-percentile evidence |
| Balanced | within ±20% of current |
| Insufficient data | <24h of metrics in window |

| HPA observed util | Status | Action |
|---|---|---|
| <60% | Red | lower target or cut requests |
| 60–80% | Yellow | moderate waste |
| ≥80% | OK | — |

Edge cases (full detail: `references/edge-cases.md`): DaemonSets cost by node count; init container >30% of pod total → flag; sidecars → `Managed Sidecars`, no auto-recommendation; <3 job runs or <24h data → `Insufficient data`; no Datadog metrics → fall back to `kubectl top` with a warning.

## Execution Steps

1. Verify `kubectl` context and Datadog MCP tools are loaded; degrade per Hard Rules if not.
2. Resolve inputs: `namespace` (required), `selector`, `lookback` (default `7d`), `policy` (default `Balanced`), cluster/env, pricing overrides `K8S_COST_CPU_EUR_PER_VCPU_MONTH`/`K8S_COST_MEM_EUR_PER_GIB_MONTH` (default `25`/`3`).
3. Inventory workloads in the namespace (kind, replicas, containers, QoS); log to audit trail.
4. Read declared requests/limits per container plus `LimitRange`/`ResourceQuota`; flag missing values.
5. Pull Datadog metrics per container per `references/datadog-queries.md`; log every query.
6. Compute recommendations via Decision Gates; classify each row; run HPA/KEDA analysis; compute savings: `cost = max(request, p95_usage) × price`, `savings = (cost_current - cost_recommended) × avg_replicas`.
7. Render the report from `templates/report-template.md`; save to `{{K8S_COST_ANALYSES_DIR}}` (fallback `./docs/cost_analyses/` with a warning) as `<YYYY-MM-DD>-<namespace>[-<selector>].md`.
8. For each Priority-1 item and each Risk Mitigation row, call `medha_add(owner="me", title=<patch summary>, description=<report path + row>)`.
9. If ≥2 reports exist for this namespace in 14 days, suggest `create-runbook`.

## Output Contract

Markdown report (from `templates/report-template.md`) at `{{K8S_COST_ANALYSES_DIR}}/<YYYY-MM-DD>-<namespace>[-<selector>].md`; one `medha_add` task per Priority-1 and Risk Mitigation row; verbal summary with total monthly savings, net impact, top 3 waste offenders, top 3 risks.

## References

- `../_shared/medha-call-convention.md` — shared `medha_add` invocation shape (owner/title/description).
- `templates/report-template.md` — full report structure, filename/storage rules, patch snippet format.
- `references/datadog-queries.md` — per-container Datadog query catalogue (Step 5) and inventory commands.
- `references/edge-cases.md` — DaemonSets, init containers, sidecars, multi-container pods, missing requests/limits.
- `references/worked-example.md` — end-to-end walkthrough, best practices, dependencies.
- `references/further-reading.md` — PerfectScale Podfit methodology and Kubernetes docs this skill derives from.
- `../k8s-error-analyzer/SKILL.md` — sibling skill, same audit-trail contract.
- `../../docs/k8s-optimizer-cost.md` — human-facing usage guide with policy decision tree.
