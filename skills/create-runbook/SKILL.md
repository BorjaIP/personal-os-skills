---
name: create-runbook
description: 'Trigger: same failure seen two or more times, "create a runbook", "promote this to a runbook", on-call procedure for a known failure. Promotes triage notes in ops/<source>/ into a runbook under ops/runbooks/.'
license: Apache-2.0
metadata:
  family: ops
  author: "BorjaIP"
  version: "1.0"
---

## Activation Contract

Load when the same class of failure appears in >= 2 triage notes under `ops/<source>/`, on-call is expected to handle the same failure mode "blind" at 3am, the user explicitly asks to create/promote a runbook or document a procedure, or a fix touches several systems and a checklist would save time next time. Refer to `../../docs/triage-architecture.md` for the full promotion pipeline (triage → runbook → incident → knowledge). Do NOT use for one-off events with no repeatable procedure — those go to `ops/incidents/` as post-mortems (see Decision Gates).

## Hard Rules

- If fewer than two triage notes are provided, warn that promotion is usually only justified after a second occurrence, but proceed if the user confirms.
- Never put `[[wikilinks]]` inside YAML frontmatter — quoted form doesn't resolve, unquoted form breaks YAML. Keep frontmatter plain strings; put every wikilink in a body `## Related`/`## References`/`## History` section.
- All triage notes being merged must agree on root cause. If they don't, escalate to the user — you may be merging two different failure classes.
- Pick the narrowest useful scope: one runbook answers one class of failure, not "everything about X".
- Backlink every source triage note with a "Promoted to runbook" section appended at the bottom (never rewrite the triage body) and flip its `status:` to `resolved`.

## Decision Gates

| Condition | Outcome |
|-----------|---------|
| Repeated symptom, procedural fix exists | Runbook only (`ops/runbooks/`) |
| User-visible impact, cross-team response, SEV-1/SEV-2 | Runbook + Incident post-mortem (`ops/incidents/`) |
| One-off weird thing, no clear fix | Keep as triage, do not promote |

An incident is a frozen post-mortem for one event; a runbook is a living procedure, updated every time the fix changes. They are complementary, not alternatives.

## Execution Steps

1. Read every triage note in full. Cross-compare symptom surface, detection signals, root cause, affected resources, fix(es) applied, and verification.
2. Decide the runbook slug and scope (derive from the common resource/symptom if not given). Good: `airflow-db-clean-oom.md`. Bad: `airflow-problems.md` (too broad, will rot).
3. Write `{{RUNBOOKS_DIR}}/<slug>.md` using `templates/runbook-template.md` verbatim as structure (`mkdir -p "{{RUNBOOKS_DIR}}"` first). If the placeholder wasn't substituted, fall back to `./docs/runbooks/` and warn the user.
4. Append the "Promoted to runbook" backlink section to each source triage note and flip its `status:` to `resolved`.
5. Call `medha_add(owner="me", title=<follow-up summary>, description=<new runbook path> + follow-up text)` once per unresolved "Candidate follow-up" (risks the runbook alone cannot fix, e.g. "add alerting", "update LimitRange"), so they survive past the chat session.
6. Report to the user: runbook path, which triage notes were backlinked, and the full Candidate follow-ups list (including any now tracked in Medha).

## Output Contract

New file at `{{RUNBOOKS_DIR}}/<slug>.md` following `templates/runbook-template.md`. Report: runbook path, backlinked triage note paths, Candidate follow-ups list, and any `medha_add` calls made.

## References

- `../_shared/medha-call-convention.md` — shared `medha_add` invocation shape (owner/title/description).
- `templates/runbook-template.md` — full runbook frontmatter + body structure.
- `references/best-practices.md` — best practices, anti-patterns, worked example.
