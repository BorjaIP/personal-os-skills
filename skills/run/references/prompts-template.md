# PROMPTS.md Format

Path: `{{OBSIDIAN_VAULT}}/meridian/<slug>/PROMPTS.md`

Each prompt is a `## <title>` section. The section **body** is the full prompt
(multi-line, code, anything). New prompts are appended at the **bottom**.

```markdown
---
project: data-charts
type: prompts
---

# PROMPTS - data-charts

> Write a new prompt as a `## <title>` section at the bottom.
> `run` executes the last ACTIVE section (no `<!-- run: -->` marker) and then strikes it.

## fix the date parser
Your full prompt here...
multiple lines, code, whatever.
```

- **Active prompt** = the last (bottom-most) `##` section whose heading does NOT
  contain a `<!-- run: ... -->` marker.
- An executed prompt's heading looks like:
  `## ~~fix the date parser~~ <!-- run: 2026-06-05 11:44 -->`

## Creation template

Used when the project folder exists but `PROMPTS.md` is missing:

```markdown
---
project: <slug>
type: prompts
---

# PROMPTS - <slug>

> Write a new prompt as a `## <title>` section at the bottom.
> `run` executes the last ACTIVE section (no `<!-- run: -->` marker) and then strikes it.
```
