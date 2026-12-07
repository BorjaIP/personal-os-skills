# Cost & Right-Sizing Report Template

Full structure of the report produced by `k8s-optimizer-cost`. Wikilinks rule: same contract as
`k8s-error-analyzer` — never put `[[wikilinks]]` inside the YAML frontmatter; keep frontmatter as
plain strings, put every wikilink in `## Related` at the bottom of the body.

```markdown
---
title: <namespace> cost & right-sizing analysis
created: <YYYY-MM-DD HH:mm>
source: k8s-cost
cluster: <cluster-or-context>
env: <staging|prod|local|other>
namespace: <namespace>
project: <inferred-project>
selector: <selector-or-all>
policy: <MaxSavings|Balanced|ExtraHeadroom|MaxHeadroom>
lookback: <7d|14d|30d|snapshot>
severity: <info|warn>
status: open
tags: [ops, k8s, cost, optimization]
---

# Kubernetes Cost & Right-Sizing Report

**Namespace:** <namespace>
**Selector:** <selector or "all">
**Cluster:** <cluster>
**Policy:** <policy>
**Lookback:** <lookback>
**Analysis Date:** <timestamp>
**Analyst:** Claude (k8s-optimizer-cost skill)

---

## Executive Summary

- **Estimated monthly savings:** €X (€Y/day)
- **Estimated monthly risk-mitigation cost:** €Z (required to fix OOM/throttle)
- **Net impact:** €(X - Z)/month
- **Workloads analyzed:** N (D deployments, S statefulsets, DS daemonsets, CJ cronjobs, J jobs)
- **Containers over-provisioned:** A
- **Containers under-provisioned (risk):** B
- **HPAs / KEDA objects with waste:** C

Brief narrative of the top 3 optimization opportunities and top 3 risks.

---

## Workload Inventory

| Kind | Name | Replicas (avg) | Containers | HPA | KEDA | QoS |
|------|------|----------------|------------|-----|------|-----|
| ...  | ...  | ...            | ...        | ... | ...  | ... |

---

## Right-sizing Recommendations

One table per workload. Example:

### Deployment: `checkout-api`

| Container | Resource | p90 | p95 | p99 | Max | Current | Recommended | Δ% | Class | €/mo saved |
|-----------|----------|-----|-----|-----|-----|---------|-------------|-----|-------|------------|
| `api`     | CPU req  | 120m | 180m | 240m | 410m | 500m | 210m | -58% | Waste | +€7.25 |
| `api`     | CPU lim  | —    | —    | —    | 410m | 1000m | 305m | -69% | Waste | — |
| `api`     | Mem req  | 420Mi | 510Mi | 640Mi | 780Mi | 1Gi | 624Mi | -39% | Waste | +€1.12 |
| `api`     | Mem lim  | —    | —    | —    | 780Mi | 2Gi | 832Mi | -59% | Waste | — |

Add a single-line rationale per workload (e.g. "Steady low-utilisation service; safe to cut requests ~60%.").

---

## Waste Leaderboard (Top 10)

| # | Workload / Container | Waste €/mo | Dominant driver |
|---|----------------------|------------|-----------------|
| 1 | ...                  | ...        | CPU requests    |

---

## Risk Mitigation (Must-fix, Cost UP)

Containers with confirmed OOMKilled, CPU throttling, or memory climbing. These recommendations
INCREASE cost but are required for stability. Each row here gets its own `medha_add` task.

| Workload / Container | Issue | Evidence (count/ratio) | Recommended action | Cost delta |
|----------------------|-------|------------------------|--------------------|-----------|
| ...                  | OOM   | 14 events in 7d         | Mem req 512Mi → 768Mi, lim 1Gi → 1.5Gi | +€4.10/mo |

---

## HPA / KEDA Analysis

| HPA / ScaledObject | Target | Observed p95 utilization | Status | Recommendation |
|--------------------|--------|---------------------------|--------|----------------|
| `checkout-api-hpa` | CPU 80% | 34% | Red (waste) | Drop CPU target to 65% OR cut requests -50% |
| ...                | ...    | ...                       | ...    | ...            |

Include replicas observed (min/avg/max) and whether `maxReplicas` was hit.

---

## Jobs & CronJobs

For each Job / CronJob with ≥3 successful runs in the window:

| Job | Runs observed | Peak CPU | Peak Mem | Current req/lim | Recommended req/lim |
|-----|---------------|----------|----------|------------------|---------------------|
| ... | ...           | ...      | ...      | ...              | ...                 |

Jobs with <3 runs: list under `Insufficient data`, no recommendation.

---

## Actionable Patches

Ready-to-apply YAML snippets. Prefer Helm values patches when the source is a chart; otherwise `kubectl patch`.

```yaml
# Deployment: checkout-api
resources:
  requests:
    cpu: 210m      # was 500m
    memory: 624Mi  # was 1Gi
  limits:
    cpu: 305m      # was 1000m
    memory: 832Mi  # was 2Gi
```

```bash
kubectl -n <namespace> set resources deployment/checkout-api \
  --containers=api \
  --requests=cpu=210m,memory=624Mi \
  --limits=cpu=305m,memory=832Mi
```

---

## Managed Sidecars — review manually

Sidecars (e.g. `istio-proxy`, `datadog-agent`, `vault-agent`) are listed here without automatic
recommendations. Owners of those integrations should right-size them centrally.

| Container | Present in # pods | Current CPU req/lim | Current Mem req/lim |
|-----------|--------------------|----------------------|----------------------|

---

## Recommendations

### Priority 1 — Immediate savings (low risk)
1. [Specific workload + change + €/mo saved] — gets its own `medha_add` task.

### Priority 2 — Short-term tuning
1. HPA threshold adjustments
2. Add missing requests on containers that currently have none

### Priority 3 — Long-term / architectural
1. Consolidate low-utilisation workloads
2. Review node groups (Infrafit) — out of scope of this skill
3. Set `LimitRange` defaults for the namespace

---

## Command Audit Trail

| # | Timestamp | Command / MCP call | Purpose |
|---|-----------|--------------------|---------|
| 1 | HH:MM:SS  | `kubectl get deployments,statefulsets,daemonsets,cronjobs,jobs,hpa,scaledobjects,pdb -n <ns> -o wide` | Namespace inventory |
| 2 | HH:MM:SS  | `kubectl get deployment <name> -n <ns> -o json` | Declared resources |
| 3 | HH:MM:SS  | `plugin-datadog-datadog:metrics_query(...)` | p95 memory working_set 7d |
| ... | ...     | ...                | ...   |

**Total commands executed:** X (kubectl: A, Datadog MCP: B)

**Reproducibility:** Every call above can be re-run to reproduce this analysis.

---

## Related

Every report MUST end with this section. Unquoted body-wikilinks (valid in Obsidian body, invalid in frontmatter):

- [[Kubernetes]]
- [[FinOps]]
- [[PerfectScale]]
- [[<relevant project MOC if any>]]

---

**Report Generated by:** Claude k8s-optimizer-cost skill
**Timestamp:** <ISO-8601 timestamp>
```

## Report Storage

All reports must be saved to the configured analyses directory. The default (injected at install time) is:

```
{{K8S_COST_ANALYSES_DIR}}
```

This normally points at `ops/k8s-cost/` inside the user's Obsidian vault. If the placeholder was not
replaced at install time (Obsidian not configured), fall back to `./docs/cost_analyses/` relative to
the current working directory and warn the user.

Filename format (date-first so Obsidian/Finder sort chronologically):

```
<YYYY-MM-DD>-<namespace>.md
<YYYY-MM-DD>-<namespace>-<selector-sanitized>.md       # when a selector was used
<YYYY-MM-DD>-<HHMM>-<namespace>[-<selector>].md        # when multiple reports per day
```

Examples:
- `2026-04-21-payments-staging.md`
- `2026-04-21-payments-staging-app-checkout-api.md`

Create the directory if it doesn't exist:

```bash
mkdir -p "{{K8S_COST_ANALYSES_DIR}}"
```

**Runbook promotion hint**: if the skill detects ≥2 existing cost reports for the same namespace in
the last 14 days, suggest the user promote recurring findings to a reusable runbook via the
`create-runbook` skill.
