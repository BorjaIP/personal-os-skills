---
name: second-opinion
description: 'Trigger: "review what the agent did", "second opinion on these commits", "validate agent work", "review agent changes", /second-opinion. Reviews a git diff, commit range or PR for bugs, intent drift and CLAUDE.md violations.'
license: Apache-2.0
metadata:
  family: productivity
  author: "BorjaIP"
  version: "1.0"
---

## Activation Contract

Load when the user asks to review what an agent just did, get a second opinion on commits/a PR, validate agent work before merging, or check whether the agent did what was asked. Do NOT use for a standard PR review without agent context (`/code-review` directly) or to execute/plan new work (`mdn-run`/`mdn-plan`).

## Hard Rules

- Read-only against git and GitHub — never commit, push, or merge as part of this review.
- No fabricated findings — if an agent finds nothing, record "no issues" and continue. Never invent issues to fill the report.
- No build steps — do not run tests, linters, or type-checkers; assume CI handles those.
- Cite everything — every finding must include a file path and line reference.
- Filter out findings scored < 75 before reporting or acting on them.
- Keep descriptions brief; no emoji beyond the verdict line.

## Decision Gates

| Scope input | Resolution |
|-------------|------------|
| `pr:<N>` given | scope = PR: `gh pr diff <N>` + `gh pr view <N>` |
| Commit range mentioned | scope = commits: `git log <range> --oneline` + `git diff <range>` |
| Neither given | scope = local: `git status` + `git diff HEAD` |

| `create_plan` value | Behavior when findings >= 75 exist |
|---------------------|-------------------------------------|
| `yes` | Enter Plan Mode automatically with findings as requirements |
| `ask` (default) | Ask the user; proceed only on explicit confirmation |
| `no` | Skip the plan, still log the Medha hook (see Execution Steps) |

## Execution Steps

1. Detect scope per the Decision Gates table; read the root `CLAUDE.md` (if present); restate scope and intent to the user before proceeding. If intent wasn't stated, ask before continuing.
2. Collect the diff per scope (changed files, full diff, commit messages).
3. Launch 4 parallel review agents (single message): Intent Alignment, Bug Scan (shallow, skip pre-existing issues/nitpicks), CLAUDE.md Compliance, Historical Context (`git blame` for conflicts with prior invariants). Apply the false-positive guidelines in `references/review-agents.md` to all four.
4. Launch a parallel Haiku agent per finding to score it 0-100 using the rubric in `references/review-agents.md`. Filter out scores < 75.
5. PR scope only, and `create_plan != no`: launch an agent running the built-in `code-review` command on the PR; merge its findings (labelled `[code-review]`) under the same >= 75 filter.
6. Consolidate and report using the format in `references/report-format.md`.
7. If findings >= 75 exist, follow the `create_plan` Decision Gates row.
8. Medha hook: if findings with score >= 75 exist AND the user did not request `create_plan` (i.e. `create_plan=no`, or declined when asked), call `medha_add(owner="me", title=<top finding summary>, description=<diff/PR scope> + top finding(s) with file:line)` so the flagged issues survive past the chat session. Skip the call whenever a correction plan was actually created — the plan is already the durable artifact.

## Output Contract

Markdown report per `references/report-format.md` printed in the conversation (Intent, Verdict, Findings with score/file:line, Clean Dimensions, Recommendation). If zero findings survive the >= 75 filter: "No issues found", stop. Record whether a Medha task was created and why/why not.

## References

- `../_shared/medha-call-convention.md` — shared `medha_add` invocation shape (owner/title/description).
- `references/review-agents.md` — the 4 review agents' focus areas, false-positive guidelines, and the 0-100 scoring rubric.
- `references/report-format.md` — exact Markdown report template.
