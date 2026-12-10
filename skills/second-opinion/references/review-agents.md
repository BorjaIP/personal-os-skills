# Review Agents, False-Positive Guidelines, Scoring Rubric

## Parallel review agents (Step 2 in SKILL.md)

Launch 4 Sonnet agents in parallel (single message, 4 Agent tool calls):

| Agent | Focus |
|---|---|
| #1 — Intent Alignment | Does the change do what the stated intent asked? Is anything missing or added beyond scope? |
| #2 — Bug Scan | Shallow scan for obvious bugs in the diff. Skip pre-existing issues and pedantic nitpicks. |
| #3 — CLAUDE.md Compliance | Does the code follow the instructions in the relevant CLAUDE.md files? |
| #4 — Historical Context | Run `git blame` on modified files; flag conflicts with prior invariants or recent related changes. |

Each agent returns a list of findings with: description, estimated severity (low / medium / high), and justification.

## False positive guidelines (all agents)

Identical to the built-in code-review plugin:

- Pre-existing issues not touched by this diff.
- Something that looks like a bug but is not.
- Pedantic nitpicks a senior engineer would not call out.
- Issues a linter or type-checker would catch — assume CI handles those.
- General quality concerns (test coverage, documentation) unless CLAUDE.md explicitly requires them.

## Scoring rubric (0-100, verbatim)

- **0**: False positive. Does not survive light scrutiny or is a pre-existing issue.
- **25**: Possible issue, unverified. May be a false positive.
- **50**: Real issue, but minor or unlikely to be hit in practice.
- **75**: Important issue, well-verified, likely to occur in practice.
- **100**: Critical and confirmed. Will definitely occur frequently.

Filter out findings with score < 75. If no findings remain, the agent work is clean — report that and stop.
