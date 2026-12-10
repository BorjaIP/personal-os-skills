---
name: meet
description: 'Trigger: "enhance my meeting notes", "structure this meeting", a .md file in meetings/notes/. Turns raw notes (plus the Whisper transcript if present) into Summary, Decisions, Action Items, Open Questions and Raw Notes.'
license: Apache-2.0
metadata:
  family: productivity
  author: "BorjaIP"
  version: "1.0"
---

## Activation Contract

Load when the user asks to "enhance", "structure", or "clean up" meeting notes; a `.md` file under `meetings/notes/` with freeform notes is provided; a recording was just stopped (`meet stop`) and the note was auto-created with raw content; or the user explicitly invokes `meet` with a file path. Note path defaults to `{{OBSIDIAN_VAULT}}/meetings/notes/YYYY-MM-DD-slug.md`; ask for it if not provided and not inferable.

## Hard Rules

- Never modify the YAML frontmatter in any way — preserve it exactly, character-for-character.
- Never invent action items, decisions, or owners not mentioned in the notes or transcript.
- Never omit the `## Raw Notes` section — it must always be present, verbatim, unedited.
- Never put `[[wikilinks]]` in frontmatter; never modify or remove wikilinks present in the raw notes — they must appear verbatim in `## Raw Notes`.
- Never re-summarize the transcript verbatim — extract meaning, not words.
- Never skip an auto-detected transcription — always incorporate it when found.
- Write in English unless the original notes are in another language, in which case match that language throughout all sections.

## Decision Gates

| Situation | Action |
|-----------|--------|
| All five enhanced sections (`## Summary`, `## Decisions`, `## Action Items`, `## Open Questions`, `## Raw Notes`) already present | Warn the user, ask whether to re-enhance or abort |
| Note body has a `[[meetings/transcriptions/...]]` wikilink | Derive the transcription path from it |
| No wikilink, but `{{OBSIDIAN_VAULT}}/meetings/transcriptions/YYYY-MM-DD-slug.md` exists | Read it and incorporate it |
| No transcription found either way | Enhance from the raw notes alone |
| No decisions / action items / open questions found | Write `None recorded.` (decisions, action items) or `None.` (open questions) in that section |

## Execution Steps

1. Read the note file in full; split YAML frontmatter (preserve exactly) from body (raw input). Apply the "already enhanced" Decision Gates row if applicable.
2. Resolve and read the transcription per the Decision Gates table, if any.
3. Produce the five sections in order (Summary, Decisions, Action Items, Open Questions, Raw Notes) per `references/section-rules.md`, applying the Hard Rules (language, no invention, wikilinks untouched).
4. Reconstruct the file as original frontmatter + newline + the five sections (see `references/section-rules.md` for the exact final layout), overwriting the original note file.
5. If the note's `project:` frontmatter value matches an existing Medha project slug, call `medha_add(owner="me", title=<action item text>, description=<enhanced note path> + action item)` once per Action Item that has no explicitly named owner (no `— @name` suffix), cross-linking the note path. If no matching Medha project exists, skip silently — never force-create one.
6. Report: confirmation + path, one-line summary (e.g. "3 action items, 1 decision, 2 open questions"), note if it was already enhanced and is being re-enhanced, and which action items (if any) got a Medha task.

## Output Contract

The note file at its original path is overwritten in place: original frontmatter unchanged, followed by `## Summary`, `## Decisions`, `## Action Items`, `## Open Questions`, `## Raw Notes` (verbatim original body). Final chat report: path, one-line item counts, re-enhancement note if applicable, Medha hook outcome.

## References

- `../_shared/medha-call-convention.md` — shared `medha_add` invocation shape (owner/title/description).
- `references/section-rules.md` — per-section formatting rules, final file layout, and a full worked example.
