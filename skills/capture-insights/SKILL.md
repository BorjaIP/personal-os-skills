---
name: capture-insights
description: 'Trigger: "capture", "save this to obsidian", "remember this in my vault", /capture. Extracts engineering insights from the conversation and writes them to topic notes in the Obsidian vault after user confirmation.'
license: Apache-2.0
metadata:
  family: productivity
  author: "BorjaIP"
  version: "1.0"
---

## Activation Contract

Load only when the user explicitly asks to capture, save, or persist insights from the conversation to `{{OBSIDIAN_VAULT}}/private/`. Manual-only — never auto-trigger.

## Hard Rules

- Never write without user confirmation first (present the capture plan, use `AskUserQuestion`).
- Never modify YAML frontmatter of existing notes; preserve it exactly.
- Never delete or overwrite existing content — only append.
- Never capture ephemeral info: service URLs/dashboard links, tool installation steps, conversation-specific actions, wrapper scripts, or anything already documented in the vault.
- Never create duplicate notes — always check existing files first (`Glob **/*.md` under `private/`).
- Never add emoji to captured content; never invent information not discussed in the conversation.
- Write in the same language the user used in the conversation.
- Prefix each captured block with `<!-- captured: YYYY-MM-DD -->`; use `[[wikilinks]]` for related topics.

## Decision Gates

Category rules for a **new** note (no existing match found):

| Insight type | Target folder |
|--------------|---------------|
| Business domain knowledge (KPIs, commercial frameworks) | `business/` |
| A specific tool in the stack (database, orchestrator, monitoring) | `tools/` |
| A repo or product owned by the team | `projects/` |
| CI/CD, deployment, ops, monitoring setup | `infra/` |
| Everything else (onboarding, queries, meeting notes) | `reference/` |

Within a note, organize by scope: `## General` for org/team-wide knowledge, `## <project-name>` (with `### <subtopic>` as needed) for project-specific knowledge. Only include sections that have content.

## Execution Steps

1. Review the full conversation; extract discrete insights (topic, content, scope: general vs project-specific). Durable knowledge only — architecture/design, technical decisions and rationale, bugs with root cause, CI/CD and pipeline structure, data engineering patterns, functional requirements.
2. List existing notes: `Glob **/*.md` under `{{OBSIDIAN_VAULT}}/private/`.
3. For each insight, match it to an existing note's section (append) or propose a new note (create), using the Decision Gates table for the target folder.
4. Present the capture plan to the user (per-note list of new/appended items) and get confirmation via `AskUserQuestion`. The user may edit, remove, or add context.
5. For each confirmed insight: if appending, read the full note, find/create the relevant `##` section, append at its end, preserve frontmatter exactly. If creating, write the new note per `references/note-structure.md` and update `{{OBSIDIAN_VAULT}}/private/_index.md` with a link under the right category.
6. Report: which notes were created/updated, how many insights were captured, one-line summary per note.

## Output Contract

Updated or new `.md` files under `{{OBSIDIAN_VAULT}}/private/<category>/`, plus `_index.md` updated for new notes. Final report: list of touched notes with a one-line summary each and a total insight count.

## References

- `references/note-structure.md` — new-note template, hierarchy-within-notes example, and a full worked capture example.
