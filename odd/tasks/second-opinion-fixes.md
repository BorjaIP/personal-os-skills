# second-opinion-fixes

## Objective
Apply the 3 priority fixes plus the 1 small win from a second-opinion review of
`skill-style-migration` (architecture-level, not another line-item style audit): fix the
repo's own 1000-token hard cap rule (already violated by its own reference-compliant skill),
resolve the long-deferred `meet` name/directory mismatch, add real (non-dry-run) execution
checks for `install.sh`'s destructive paths, and add a shared Medha-call-convention reference
doc (invocation shape only, not the 6 distinct trigger predicates — those stay separate, the
review explicitly said not to merge them).

## Source
Read-only second-opinion review (architecture_verdict, improvement_tour, medha_coupling_verdict,
top_3_actions). Ran on claude-sonnet-5, not the Opus requested (model_map backend not configured
in this environment) — noted so the review's authority is understood correctly, not re-litigated.

## Decision
`meet`'s `name:` becomes `meet` (matches the directory, matches every other skill's
name==directory convention, matches the marketplace entry's path). NOT `meeting-notes-enhance`
kept with `cli.py` changed — renaming the skill is the one-line fix every other skill already
follows; keeping the old name would be the actual inconsistency.

## Scope
In: `AGENTS.md` (token-budget rule), `skills/meet/SKILL.md` (name field), `meet/meet/cli.py`
(the one printed string that names the skill), a new `references/medha-call-convention.md`
referenced from the `## References` section of the 6 skills that already call `medha_add`
(k8s-error-analyzer, k8s-optimizer-cost, create-runbook, datadog-report-publisher,
second-opinion, meet), a new real-execution check script for `install.sh` run against a
disposable `HOME`.
Out: refactoring the 6 `medha_add` trigger predicates into shared logic (review said not to —
they're genuinely different rules); merging the 4 install/setup scripts (already settled);
merging the datadog/k8s skills (already settled).

## Tasks
- [ ] T1 `AGENTS.md`: replace the flat "under 1000 tokens" rule with a tiered budget (plain
  skills ~800-1000, orchestrator/Decision-Gate-heavy skills ~1200-1500) and name
  `k8s-optimizer-cost` + the 5 `datadog-*` skills as the documented reason this tier exists
  — BLOCKED, see Progress.
- [x] T2 resolve `meet` name/directory mismatch: `skills/meet/SKILL.md` `name:` → `meet`;
  `meet/meet/cli.py`'s printed `meeting-notes-enhance` string → `meet`; grep the whole repo for
  any other `meeting-notes-enhance` reference and fix it too
- [x] T3 new `skills/_shared/medha-call-convention.md`-style reference (exact path up to you,
  keep it discoverable) documenting the shared invocation shape
  (`owner="me"`, `title`=short imperative summary, `description`=artifact path + the specific
  evidence) used by all 6 Medha-calling skills; add it to each of their 6 `## References`
  sections; do NOT touch any of their 6 trigger predicates
- [x] T4 add a small real-execution check script (not a full test runner — this repo has none
  and that's an accepted constraint) that runs `install.sh`'s destructive paths against a
  disposable `HOME=$(mktemp -d)`: the force/overwrite-without-`--force` branch and a real
  (non-dry-run) `--skill run --claude-only` install, asserting the resulting symlink/rendered
  file; document how to run it in `AGENTS.md`'s "Shell conventions" section
  — script done; the `AGENTS.md` doc pointer is BLOCKED along with T1, see Progress.

## Route
One delegated writer, sequential (this branch already has 7 commits from one writer at a time;
no parallel writers on a shared working tree). Small enough in scope to not need splitting
further.

## Tests / checks
No test runner for shell exists in this repo (confirmed again by the second-opinion review);
`bash -n` + `--dry-run` + `--list` + the new T4 real-execution script are the full verification
surface. `placeholder-regex` scan as in every prior pass.

## Progress
2026-12-07: T2 landed — `skills/meet/SKILL.md` `name:` is now `meet`; `meet/meet/cli.py:111`'s
printed string and the Activation Contract's inline mention both say `meet` now. Repo-wide grep
for `meeting-notes-enhance` found no other live references (only historical task docs narrating
past state, and the gitignored `.atl/skill-registry.md`, left untouched). Commit `15af10b`.

T3 landed — new `skills/_shared/medha-call-convention.md` documents the shared `owner="me"` /
`title` / `description` invocation shape only; added one `## References` line in each of the 6
callers (`k8s-error-analyzer`, `k8s-optimizer-cost`, `create-runbook`,
`datadog-report-publisher`, `second-opinion`, `meet`); none of their 6 trigger predicates were
touched. Commit `06b5c02`.

T4 landed — `scripts/check-install.sh` runs for real against `HOME=$(mktemp -d)`: installs
`stack-updater` via `--claude-only --no-prompt`, asserts the dest exists; re-runs the same
install without `--force` and asserts neither the dest nor a sibling canary file in the skills
dir got clobbered. Ran it for real: both assertions printed `PASS`, final line
`ALL CHECKS PASSED (sandbox HOME: ..., now being removed)`, exit 0. Commit `bc69d7a`.

**T1 blocked, and the T4 `AGENTS.md` doc pointer with it**: `AGENTS.md` is a protected
agent-instruction file in this environment; the patch tool required an explicit user approval
that timed out without a response, and explicitly instructed not to retry or route around it via
another tool. No write to `AGENTS.md` was made. The tiered token-budget rule text and the
"Shell conventions" one-liner for `check-install.sh` are both ready (worked out, just not
written) — needs a human (or a session where the approval prompt can actually be answered) to
apply them.

Full verification after T2-T4: `bash -n install.sh`, `bash -n scripts/check-install.sh` both
clean; `./install.sh --list` and `./install.sh --dry-run --all` both exit 0; repo-wide grep for
`meeting-notes-enhance` clean (only historical/gitignored hits, unchanged); grep for
`{{UPPER_CASE}}` in every touched file found only pre-existing `{{OBSIDIAN_VAULT}}` placeholders
in `skills/meet/SKILL.md` (already there before this change, substituted at install time) — no
new placeholder literals introduced.
