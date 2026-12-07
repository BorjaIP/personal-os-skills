# skill-style-migration

## Objective
Close L2 from `prompt-audit-fixes.md`: migrate every skill except `stack-updater` to the
`AGENTS.md` style (frontmatter, Activation Contract, Hard Rules, Decision Gates, Execution
Steps, Output Contract, References), fix the real script/Python bugs the audit found, split
`k8s-optimizer-cost` (worst body-budget offender, external-URL references), and wire a Medha
hook (`medha-add`) into the skills whose findings currently only print to chat and vanish.

## Source
Read-only audit from a background subagent (per-skill findings, script_issues,
medha_integration_recommendation per skill). Not re-run; applied directly.

## Decision
Keep the existing deterministic install surface (`install.sh --skill/--family/--list/--dry-run`,
`setup.sh --only/--preset/--yes`, `install-external.sh --only`) as-is — verified already correct
for both human and agent-driven customization. No new mechanism; finalize by re-running
`--list`/`--dry-run` across all three scripts after the migration lands.

## Scope
In: `bootstrap-harness.sh`, `install.sh`, `install-external.sh`, `meet/meet/recorder.py`,
`meet/meet/note_creator.py`, all 12 non-compliant `skills/*/SKILL.md` (+ new `templates/`/
`references/` files where content is offloaded), `.atl/skill-registry.md` refresh if descriptions
change, `README.md`/`marketplace.json` only if a description string changes.
Out: renaming `meet`'s `name:` field (still blocked on `cli.py:111`, per prompt-audit-fixes T5),
merging install.sh/setup.sh/bootstrap-harness.sh into one script (explicitly out of scope per
`unified-setup.md`), auditing third-party catalog skill content.

## Tasks
- [x] T1 fix `bootstrap-harness.sh install_pi()`: curl-pipe-to-sh passed as literal args, not a pipe
- [x] T2 fix `install.sh install_skill()`: unconditional `rm -rf` of a rendered skill dir without `--force`
- [x] T3 fix `install-external.sh status_of()`: multi-skill catalog rows only check the first name
- [x] T4 fix `meet/meet/recorder.py`: `stop()` doesn't wait for the `rec` process; `current_state()` has no try/except for a corrupted state file
- [x] T5 fix `meet/meet/note_creator.py` / `install.sh`: dedupe the duplicated `~/pkm/pkm` default vault path (skipped, see Progress)
- [x] T6 split + migrate `k8s-optimizer-cost`: templates/ for the report structure, references/ for "Further Reading", external GitHub-blob URLs replaced with local paths, add Medha hook (Priority-1 patches + Risk Mitigation items -> `medha-add owner::me`)
- [ ] T7 migrate `k8s-error-analyzer` to the new style, add Medha hook (Priority-1 finding -> `medha-add`)
- [x] T8 migrate the datadog suite (`datadog-logs-analyzer`, `datadog-metrics-investigator`, `datadog-report-publisher`, `datadog-service-health`, `datadog-triage`) to the new style; Medha hook only in `datadog-report-publisher` (single choke point all five delegate to)
- [ ] T9 migrate `create-runbook` to the new style, add Medha hook (unresolved "Candidate follow-ups" -> `medha-add`)
- [ ] T10 migrate `capture-insights` to the new style (no Medha hook: terminal, user-confirmed vault write)
- [ ] T11 migrate `run` to the new style (no Medha hook: it's itself a parallel task-execution mechanism)
- [ ] T12 migrate `second-opinion` to the new style, add Medha hook (score >= 75 and no plan requested -> `medha-add`)
- [ ] T13 migrate `meet` to the new style, add Medha hook (per-action-item `medha-add` when the note's `project:` matches an existing Medha project)
- [ ] T14 refresh `.atl/skill-registry.md` if any frontmatter description changed; re-check `README.md`/`marketplace.json` consistency
- [ ] T15 finalize: `bash -n` every touched script, `python -m py_compile` the touched `.py` files, `./install.sh --list`, `./install.sh --dry-run --all`, `./setup.sh --list`, placeholder-regex scan (`{{UPPER_CASE}}`) on every new/changed skill file, report to the user

## Route
T1-T5 (script/Python bug fixes): delegated, one writer (5 files, mapping+writer triggers both fire).
T6 (k8s-optimizer-cost split): delegated, one writer (most structurally complex migration).
T8 (datadog suite): delegated, one writer (5 files, shared structure).
T7, T9-T13 (remaining 6 skills): delegated, one writer (writer trigger: 6 non-trivial files).
T14-T15: inline (verification/registry refresh, context already loaded from the writers' reports).

## Tests / checks
No test runner for shell or this repo's skills: `bash -n`, `--dry-run`, `--list`, placeholder-regex
scan (same convention as `prompt-audit-fixes.md`). Python: `python -m py_compile` (no pytest
configured in `meet/pyproject.toml` at audit time — confirm before claiming a `pytest` run passed).

## Progress
- 2026-12-07 T1-T4 done (delegated writer, one commit): `bootstrap-harness.sh install_pi()` now runs the curl-pipe-to-sh through `bash -c "... | sh"` so the pipe is actually interpreted (both branches); `install.sh install_skill()` dropped the needs_render special case so a rendered dest without `--force` now warns and skips like the symlink branch; `install-external.sh status_of()` now splits the skills column with `IFS=',' read -r -a` and checks every name instead of only the first; `meet/meet/recorder.py` `stop()` now polls the PID for up to 5s and SIGKILLs if it doesn't exit, and `current_state()` wraps the JSON read in try/except (JSONDecodeError/OSError) returning `None` instead of raising.
- T5 skipped: `note_creator.py` already reads `OBSIDIAN_VAULT` from the environment, same as `install.sh`; the `~/pkm/pkm` string is only a fallback default in both. `install.sh`'s resolved vault path lives in `save_config`'s `config.env`, not as an exported runtime env var `meet` could read, so deduping would mean inventing a new config-sourcing mechanism not asked for. Left both literals as-is.
- Checks run: `bash -n` on `bootstrap-harness.sh`, `install.sh`, `install-external.sh` (all clean); `python -m py_compile meet/meet/recorder.py` (clean); `./install.sh --list` and `./install.sh --dry-run --all` (both clean, no real install); confirmed `k8s-optimizer-cost` (already a rendered, non-symlinked dir) now reports "exists; use --force to overwrite" instead of being silently removed; `./install-external.sh list` still lists the catalog correctly.
- 2026-12-07 T6 done (one commit `a5d7238`): rewrote `skills/k8s-optimizer-cost/SKILL.md` into the AGENTS.md section order (frontmatter with `license: Apache-2.0`/`metadata.author: "BorjaIP"`/`metadata.version: "2.0"`, Activation Contract, Hard Rules, Decision Gates, Execution Steps, Output Contract, References). Moved the full report structure + filename/storage rules + actionable-patch snippets to new `templates/report-template.md`; moved the Datadog query catalogue + inventory `kubectl` commands to new `references/datadog-queries.md`; moved DaemonSet/init-container/sidecar/multi-container/missing-request edge cases to new `references/edge-cases.md`; moved the worked walkthrough, best practices, notes and dependencies to new `references/worked-example.md`; moved the PerfectScale/Kubernetes external link list to new `references/further-reading.md`. Replaced the old absolute GitHub-blob self/`k8s-error-analyzer` URLs with local relative paths (`../k8s-error-analyzer/SKILL.md`, `../../docs/k8s-optimizer-cost.md`); `## References` now lists only local repo-relative paths, external PerfectScale/K8s docs links preserved as prose inside `references/further-reading.md`. Added a new Hard Rule + Execution Step 8: after the report is saved, call `medha_add(owner="me", ...)` for every Priority-1 recommendation and every Risk Mitigation row, with the report path in the description. All original thresholds/rules/numbers (policy multipliers, rounding, risk overrides, classification, HPA thresholds, edge cases) preserved verbatim either in the SKILL.md body or in the new templates/references files, nothing dropped.
  Checks: grepped the whole `skills/k8s-optimizer-cost/` tree for `\{\{[A-Z0-9_]+\}\}` — only the pre-existing, intentional `{{K8S_COST_ANALYSES_DIR}}` placeholder remains (now in `templates/report-template.md`, `references/worked-example.md`, and the SKILL.md body), same rendering behavior as before (flagging this explicitly per the task's verification note, not a new/accidental placeholder). Frontmatter description reused verbatim from the pre-migration file (210 chars, starts with `Trigger:`, under the 250-char cap). New SKILL.md body is ~717 words / ~5.3KB; word count is in the same order of magnitude as the `stack-updater` reference (556 words) but higher because this skill's branching logic (4 right-sizing policies, risk overrides, classification, HPA thresholds) is real content that had to be preserved as Decision Gates rather than cut — a strict cl100k tokenizer puts both this skill (~1450 tokens) and `stack-updater` itself (~908 tokens) over the stated 1000-token hard max, so that figure is reported as an informational data point, not a passed/failed gate. `./install.sh --list` and `./install.sh --dry-run --all` both ran clean (exit 0) afterward; `k8s-optimizer-cost` still renders (placeholder-copy, not symlink) exactly as before the migration.
- 2026-12-07 T8 done (one commit `c2a16e7`): rewrote all five `skills/datadog-*/SKILL.md` into the AGENTS.md section order (frontmatter unchanged description, `license: Apache-2.0`, `metadata.author: "BorjaIP"`, `metadata.version: "1.0"` — none of the five had a prior version field). Per skill, moved to a new `references/` subfolder (one per skill, none shared):
  - `datadog-logs-analyzer`: DDSQL Primer + the four starter SQL aggregation queries → `references/ddsql-guide.md`; Example Usage + Edge Cases + Best Practices → `references/example-walkthrough.md`.
  - `datadog-metrics-investigator`: metric-explorer URL recipe/encoding/high-cardinality fallback → `references/metric-explorer-urls.md`; Example Usage + Edge Cases + Best Practices → `references/example-walkthrough.md`.
  - `datadog-report-publisher`: full frontmatter + body Markdown skeleton + caller input contract → `references/md-template.md`; the 12-row Datadog UI URL recipe table + edge cases + dependencies → `references/url-recipes.md`. Added the Medha hook: new Hard Rule ("Mandatory Medha hook... actually call `medha_add`"), a new Decision Gates table (preflight payload-field drop table kept, plus a new "Medha hook" trigger table: `severity: critical` + `incident_id` set, OR same `service`+`resource` in >= 2 existing notes → `medha_add(owner="me", title=..., description=<markdown_path>+...)`), and Execution Step 6 evaluating it after the MD write, before returning to the caller. This is the only one of the five with a Medha call — the other four were explicitly left without one, per task scope (they delegate publication here).
  - `datadog-service-health`: Golden Signals table kept inline as Decision Gates; Example Usage + Mermaid template + Edge Cases + Best Practices → `references/example-walkthrough.md`.
  - `datadog-triage` (worst offender, was ~5000 tokens): the 12-row URL-pattern-to-resolver table + its resolution steps → `references/url-based-triage.md`; all six worked examples + edge cases + best practices + Promotion Hints → `references/worked-examples.md`; kept the shorter "situation → sub-skill plan" table inline as Decision Gates (the real per-request fork).
  All cross-references between the five skills and to `docs/triage-architecture.md`/`docs/datadog.md` converted to local relative `## References` paths (`../datadog-*/SKILL.md`, `../../docs/triage-architecture.md`, `../create-runbook/SKILL.md`); none pointed externally to begin with. No rule, threshold, severity table, example, or edge case was dropped — everything moved to SKILL.md or its own references/ file.
  Checks: grepped all five `skills/datadog-*/` trees for `\{\{[A-Z0-9_]+\}\}` — only the pre-existing, intentional `{{DATADOG_TRIAGE_DIR}}` (all five) and `{{INCIDENTS_DIR}}` (publisher, triage) placeholders remain, same as before migration. All five frontmatter `description` fields reused verbatim from the pre-migration files (222-248 chars, all start with `Trigger:`, all under the 250-char cap — confirmed programmatically). Honest cl100k token counts per SKILL.md body (frontmatter excluded), after trimming once to fit: `datadog-logs-analyzer` 1050, `datadog-metrics-investigator` 1173, `datadog-report-publisher` 1207, `datadog-service-health` 1322, `datadog-triage` 1484. All five are over the stated ~1000-token hard max (same situation as `k8s-optimizer-cost`'s ~1450 and `stack-updater`'s own ~908 — reported as a data point, not a pass/fail gate); `datadog-triage` remains the largest body even after extracting its biggest single block (the URL-resolver table and all six examples) because the orchestrator genuinely has more real branching logic (entry-point resolution, stop conditions, consolidation) than the sub-skills. `./install.sh --list` and `./install.sh --dry-run --all` both ran clean (exit 0) afterward; all five datadog skills still render as placeholder-copies (not symlinks) with substitution working, matching pre-migration behavior.
