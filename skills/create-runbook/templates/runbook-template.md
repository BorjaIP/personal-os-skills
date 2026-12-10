# Runbook Template

**IMPORTANT — wikilinks policy for this vault**:
- **Never** put `[[wikilinks]]` inside YAML frontmatter. The quoted form (`- "[[Foo]]"`) does not resolve as a link in this Obsidian setup, and unquoted form (`- [[Foo]]`) breaks YAML parsing.
- Keep frontmatter values as plain strings (tags, status, dates, owners, etc.).
- Put every `[[wikilink]]` in a dedicated `## Related` / `## References` / `## History` section in the **body** of the note. Use unquoted `- [[Foo]]`, which is exactly the pattern used across `notes/`.

```markdown
---
title: <One-line human-readable title of the failure class>
tags: [runbook, <topic-tags>]
applies_to: [<systems-or-services>]
first_seen: <YYYY-MM-DD from earliest triage>
last_updated: <YYYY-MM-DD today>
severity_when_triggered: <info|warn|error|critical>
status: active   # active | archived
owners: [<team-or-person>]
source_triages:
  - ops/<source>/<triage-1>
  - ops/<source>/<triage-2>
---

# <Title>

## TL;DR

One paragraph: what fails, why it fails, what to do. Written so someone paged at 3am can skim it in 30 seconds.

## Symptoms

How to recognise this failure. Bullet list of observable signals:

- Alert: `<alert name / Datadog monitor>`
- Pod state: e.g. `OOMKilled`, `CrashLoopBackOff`, `0/1 Ready for > Nm`
- Log line: `<copy the diagnostic line verbatim>`
- Metric shape: e.g. "memory ramps to limit then drops to 0 within Ns"

## Detection checklist

Quick commands/queries to confirm this is the right runbook for the situation:

```bash
# Confirm the failure class
<command 1>
<command 2>
```

Expected output that says "yes, this is it":

```text
<evidence excerpt>
```

## Root cause

One or two paragraphs describing *why* it happens. Link out to the knowledge MOC (e.g. `[[Kubernetes]]`) for background concepts — do not re-teach Kubernetes here.

## Resolution

Numbered steps. Each step includes the exact command/PR change and expected result.

1. **<Step title>** — what, why, how:
   ```bash
   <command>
   ```
   Expected: `<what success looks like>`.

2. **<Next step>** …

### Verification

After the resolution, confirm the fix with:

```bash
<verification command>
```

Expected: `<success criteria>`.

## Rollback

If the fix makes things worse:

1. <revert command / PR>
2. <notify channel>

## Known variants

Sub-cases where the procedure diverges (e.g. different env, different resource flavour). Keep short.

## Prevention / follow-ups

Longer-term work to eliminate the failure class. Cross-reference tasks in `meridian/<project>/tasks/` if they exist.

- [ ] <follow-up 1>
- [ ] <follow-up 2>

## History

Use unquoted body-wikilinks — they render correctly here (unlike frontmatter quoted ones).

| Date | Triage note | Environment | Resolved by |
|------|-------------|-------------|-------------|
| <YYYY-MM-DD> | [[ops/<source>/<file>]] | staging/prod | PR link |
| <YYYY-MM-DD> | [[ops/<source>/<file>]] | staging/prod | PR link |

## References

- [[<related MOC>]]
- [[Kubernetes]]
- External: <docs link if any>
```
