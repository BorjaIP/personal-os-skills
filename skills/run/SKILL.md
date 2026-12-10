---
name: run
description: 'Trigger: "run", "run my prompt", "ejecuta mi prompt", /run. Executes the latest active prompt from the project PROMPTS.md in the Obsidian vault as if typed in chat, then strikes it through.'
license: Apache-2.0
metadata:
  family: productivity
  author: "BorjaIP"
  version: "1.0"
---

## Activation Contract

Load when the user says `run`, `/run`, "ejecuta mi prompt", "run my prompt", or similar. Manual-only. This is a different skill from `mdn-run` (Meridian task execution) — `run` only reads/executes free-form prompts from `PROMPTS.md`, it never touches tasks or plans.

## Hard Rules

- Never guess the project slug from anything other than the current working directory's basename; match is exact.
- Never auto-create the Meridian project folder — error out instead if it's missing.
- Never execute a section that already has a `<!-- run: -->` marker.
- Never modify, reorder, or delete other sections or the frontmatter.
- Never strip or rewrite the prompt body when striking it through.
- The `<!-- run: ... -->` marker is the source of truth for "already executed"; the `~~...~~` strikethrough is only visual history.

## Decision Gates

| Situation | Action |
|-----------|--------|
| `{{OBSIDIAN_VAULT}}/meridian/<slug>/` doesn't exist | Stop: "No Meridian project found for \"<slug>\". Create it first, e.g. `/mdn-init name:<slug>`." Do nothing else. |
| Project folder exists, `PROMPTS.md` missing | Create it from `references/prompts-template.md`, tell the user to write a prompt and run again, stop. |
| No active section in `PROMPTS.md` | Tell the user "No pending prompts in `<slug>`." and stop. |
| Active section found | Execute it (Execution Steps 3-6). |

## Execution Steps

1. Resolve `<slug>` = basename of the current workspace/working directory (exact match).
2. Check `{{OBSIDIAN_VAULT}}/meridian/<slug>/` exists; apply the Decision Gates row if not.
3. Locate `PROMPTS.md` in that folder; apply the Decision Gates row if missing.
4. Read `PROMPTS.md`. Find the last `##` section whose heading does NOT contain `<!-- run:` — its body (everything to the next `##` heading or EOF, excluding frontmatter/title) is the active prompt. Apply the Decision Gates row if none found.
5. Treat the extracted body as a new user instruction and execute it directly in the current session, with full context access, exactly as if typed in chat. Do not summarize it back first.
6. After execution, rewrite the executed section's heading to `## ~~<original title>~~ <!-- run: YYYY-MM-DD HH:MM -->` (current local date/time), leaving the body untouched. Write the file back, preserving frontmatter and all other sections exactly.

## Output Contract

One-line summary: which prompt was executed (its title) and what it did. `PROMPTS.md` updated in place with the executed section struck through and marked.

## References

- `references/prompts-template.md` — `PROMPTS.md` file format and creation template.
