# Per-Section Rules, Final Layout, Worked Example

## Section order and rules

#### `## Summary`
2-4 sentences capturing the meeting's purpose, key discussion points, and outcome. Be concrete — mention names, systems, or projects if present. Do not invent information not in the notes or transcript.

#### `## Decisions`
Bullet list of firm decisions made during the meeting. Each bullet starts with the decision in the past tense.
- If no decisions are recorded, write: `None recorded.`

#### `## Action Items`
Bullet list of tasks that need to be done after the meeting. Format each as:
```
- [ ] <action verb> <specific task> — <owner if mentioned>
```
Use `— @name` if an owner is named, omit if unknown.
- If none, write: `None recorded.`

#### `## Open Questions`
Bullet list of unresolved questions, deferred topics, or things that need follow-up. These are things NOT decided.
- If none, write: `None.`

#### `## Raw Notes`
The original body content verbatim, unchanged. Copy it exactly as it appeared in the input — do not edit, reformat, or summarize. This is the source of truth.

## Final file layout

```
---
<original frontmatter unchanged>
---

## Summary
...

## Decisions
...

## Action Items
...

## Open Questions
...

## Raw Notes
<original body verbatim>
```

## Worked example

**Input note** (`meetings/notes/2026-04-27-standup.md`):
```markdown
---
date: 2026-04-27
attendees: [borja, alice, rob]
tags: [meeting]
project: infra
---

[[meetings/transcriptions/2026-04-27-standup]]

Discussed k8s cost spike. Rob will check PerfectScale. Alice to open ticket for node pool review. Still unclear if staging is affected.
```

**Output** (same file, overwritten):
```markdown
---
date: 2026-04-27
attendees: [borja, alice, rob]
tags: [meeting]
project: infra
---

[[meetings/transcriptions/2026-04-27-standup]]

## Summary

The standup focused on an unexpected cost spike in the k8s cluster. Rob will investigate whether PerfectScale is over-shrinking node pools, and Alice will open a ticket to review the node pool configuration. Staging impact remains unclear.

## Decisions

- Rob owns the PerfectScale investigation before the next standup.
- A ticket will be opened for node pool review.

## Action Items

- [ ] Investigate PerfectScale cost impact on k8s cluster — @rob
- [ ] Open ticket for node pool review — @alice

## Open Questions

- Is the cost spike also present in the staging environment?

## Raw Notes

[[meetings/transcriptions/2026-04-27-standup]]

Discussed k8s cost spike. Rob will check PerfectScale. Alice to open ticket for node pool review. Still unclear if staging is affected.
```

In this example, both action items name an owner (`@rob`, `@alice`), so no Medha hook fires even if `infra` matched a Medha project slug — the hook only triggers for action items with no explicitly named owner.
