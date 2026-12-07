# Markdown Template

**Frontmatter contract (no wikilinks inside YAML — keep values as plain strings):**

```yaml
---
title: <short human title — e.g. "data-ai-studio-backend staging latency p95 spike">
created: <YYYY-MM-DD HH:mm>
source: datadog
source_skill: <source_skill>
env: <staging|prod|local|other>
service: <service-or-empty>
project: <inferred-project-or-empty>
resource: <resource-or-empty>
severity: <info|warn|error|critical>
status: open
incident_id: <dd-incident-id-or-empty>
tags: [ops, datadog, triage]
---
```

> Frontmatter never contains `notebook_url` or `notebook_status` — those fields are forbidden by the Hard Rules.

**Body skeleton:**

```markdown
# <Short human title>

**Source skill:** `<source_skill>`
**Scope:** `<service>` / `<env>` / `<resource>`
**Severity:** `<severity>`
**Datadog deep-links (live):**
- [<label>](<url>)
- [<label>](<url>)
- ...
**Created:** <YYYY-MM-DD HH:mm>

---

## Executive Summary

<from findings.Executive Summary>

---

## Evidence

| # | Finding | MCP Tool | Query / Params | Datadog Link |
|---|---------|----------|----------------|--------------|
| 1 | ... | `aggregate_spans` | `service:foo env:staging` | [traces](https://app.datadoghq.com/apm/traces?...) |
| 2 | ... | `analyze_datadog_logs` | `SELECT ... FROM logs WHERE ...` | [logs](https://app.datadoghq.com/logs?...) |

> Every row of the evidence table MUST have a clickable Datadog Link. If the MCP returned data with no natural UI URL (e.g. service-catalog metadata), put `n/a` and explain in the row.

---

## Timeline

<from findings.Timeline, if provided>

---

## Root Cause

<from findings.Root Cause>

---

## Recommendations

### P1 — Immediate
- ...

### P2 — Short-term
- ...

### P3 — Long-term / Follow-up
- ...

---

## Query Audit Trail

| # | Timestamp | MCP Tool | Arguments (summary) | Purpose |
|---|-----------|----------|---------------------|---------|
| 1 | HH:MM:SS | `search_datadog_services` | `team=data-ai-agents` | Locate owned services |
| ... | ... | ... | ... | ... |

**Total queries executed:** X

---

## Next Steps

<from findings.Next Steps — see datadog-triage SKILL for the master-report template; sub-skills typically contribute 2-4 bullets here>

---

## Related

- [[Observability]]
- [[Datadog]]
- [[<project-MOC-if-known>]]
<!-- if related_artefacts was passed, append one bullet per artefact as an unquoted Obsidian wikilink -->
```

## Filename / scope_slug Examples

- `2026-04-21-data-ai-studio-backend-staging.md`
- `2026-04-21-1530-incident-INC-1234-checkout-web.md`
- `2026-04-21-logs-data-ai-mcp-timeout-pattern.md`

scope_slug priority order: `incident_id` present → `incident-<id>-<service>`; `service` present → `<service>-<env>[-<resource-slug>]`; otherwise → `<source_skill-suffix>-<resource-slug>`.

## Caller Input Contract

The caller must provide:

1. **source_skill** (required): `datadog-triage` | `datadog-service-health` | `datadog-logs-analyzer` | `datadog-metrics-investigator`.
2. **scope** (required): `{ service (optional), env (required), project (optional), resource (optional), severity (required), incident_id (optional) }`.
3. **findings** (required): `Executive Summary` (mandatory), `Evidence` (mandatory), `Timeline` (optional), `Root Cause` (optional), `Recommendations` (mandatory, P1/P2/P3), `Query Audit Trail` (mandatory), `Next Steps` (mandatory for `datadog-triage`, recommended for sub-skills).
4. **datadog_links** (optional but strongly recommended): curated live URLs for the MD header.
5. **related_artefacts** (optional): paths to other triage notes/runbooks/incidents to backlink as Obsidian wikilinks.
