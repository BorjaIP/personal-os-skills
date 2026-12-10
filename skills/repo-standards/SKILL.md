---
name: repo-standards
description: 'Trigger: "repo rules", "no comments", "split this file", "folder structure", "imports between folders". Applies the house rules for any repo: no comments unless asked, everything under src/, 300-line cap, folders by product vocabulary, and the lint or import tooling that enforces each rule in TypeScript, Python, Go and Rust.'
license: Apache-2.0
metadata:
  family: engineering
  author: "BorjaIP"
  version: "1.0"
---

# Repo standards

Borja's house rules for every project, and the machinery that enforces them without asking anyone to remember. The ladder is the point: a rule that lives only in prose gets broken, a rule that lives in the language's own tooling cannot be merged past.

## When to Use

- Starting a project, or the first commit after the layout exists.
- "no comments", "split this file", "this folder is a mess", "why is everything in src".
- Reviewing a PR where a file crossed 300 lines or reached into another folder.
- Before adding a linter: check whether the current one already covers the rule.

## The rules

1. **No comments** unless Borja asks for them. Not explanatory comments, not section dividers, not "why" comments. The code names things; the names carry the meaning. Allowed without asking: license headers, and tool directives (`# noqa`, `# type:`, `// eslint-disable`, `//go:`), because those are instructions to a machine.
2. **Everything under `src/`**, one module per file, no file over **300 lines**. Above 300, split by responsibility, never by line number.
3. **Folders over flat files.** A `src/` with 40 loose files is a failure, not an achievement. Group by the product's own vocabulary (orders, billing, sync, auth), not by technical layer. There is no universal tree; there is the tree that matches what is being built, and it must be explainable in one sentence per folder.
4. **Push every rule down the ladder** as far as the language allows: structure → lint → test → script. Only what cannot be checked stays in prose.
5. **Forbid the imports that make the mess.** Sibling folders do not reach into each other's internals; a layer does not import upward; a feature does not import another feature's private parts. Every language has a tool for this (see `references/languages.md`).

Boundaries for the script go in `repo-rules.json` at the repo root; the language linters read their own config, and the script covers the cases they do not.

```json
{ "forbid": [ { "from": "src/features/orders", "to": "src/features/billing" } ] }
```

## The ladder

| Rung | What it does | Where it lives |
|---|---|---|
| Structure | makes the mistake impossible to write | folder layout, module privacy, one-way folders |
| Lint | rejects the mistake before commit | ESLint, pylint/ruff, golangci-lint, clippy |
| Test | proves behavior stays while structure moves | unit + a boundary test |
| Script | covers what no tool covers (file length in Rust, comments anywhere) | `scripts/check_repo.py` |
| Prose | judgment calls only | this skill, `AGENTS.md`, a `README` line |

When a rule keeps coming back in review, it is not a prose problem: move it one rung up.

## Procedure, new project

1. Detect the language and the existing tooling (`package.json`, `pyproject.toml`, `go.mod`, `Cargo.toml`). Never add a second linter where the project already has one.
2. Create `src/` and the first two or three folders by product vocabulary. Say the one-sentence purpose of each.
3. Paste the matching config from `references/languages.md`: 300-line cap, no-cross-folder imports, comment ban where the tool supports it.
4. Wire `scripts/check_repo.py` into the same command as the linter (npm script, `make check`, pre-commit), so one command fails on everything.
5. Write the four lines in `AGENTS.md` that point at the checks. The rules live in the config, not in the prose.

## Procedure, existing project

1. Run the audit, do not read the repo by hand:

   ```bash
   python3 scripts/check_repo.py . --max-lines 300
   ```

2. Report the top offenders, not the total: the files over the cap, the folders that are too flat, the imports that cross a boundary, the comment count per file.
3. **Ratchet, do not rewrite.** Turn the check on for changed files first (lint-staged, pre-commit, a CI step that only inspects the diff). A repo with 40 offenders gets fixed by attrition, and the check guarantees it does not grow.
4. Only after the ratchet holds: split the worst files, one per PR, behavior unchanged, tests green before and after.

## Rules of judgment

- 300 lines is a ceiling, not a target. A 120-line file is not better than a 280-line one if it splits a single idea.
- Split by responsibility with a name. If the split needs a `utils.py` or a `helpers/`, the boundary is wrong.
- A folder that exists for one file is a smell; a `src/` with one folder is fine.
- Do not ban comments in generated code, migrations, or vendor directories. Exclude them in the config, never by hand.
- The comment ban is about code, not about documentation: `README`, API docs and docstrings that a user reads are a different artifact. Ask before deleting those.
- Never move files in the same PR as a behavior change.

## Verification

- [ ] `check_repo.py` exits 0, or the remaining findings are listed by path
- [ ] The project's own linter rejects an over-limit file (prove it by adding one line past the cap and running it)
- [ ] An import across a forbidden boundary fails CI (prove it once, then revert the proof)
- [ ] No new dependency was added for a check the language already ships
