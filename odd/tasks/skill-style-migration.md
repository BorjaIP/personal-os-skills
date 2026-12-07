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
- [ ] T6 split + migrate `k8s-optimizer-cost`: templates/ for the report structure, references/ for "Further Reading", external GitHub-blob URLs replaced with local paths, add Medha hook (Priority-1 patches + Risk Mitigation items -> `medha-add owner::me`)
- [ ] T7 migrate `k8s-error-analyzer` to the new style, add Medha hook (Priority-1 finding -> `medha-add`)
- [ ] T8 migrate the datadog suite (`datadog-logs-analyzer`, `datadog-metrics-investigator`, `datadog-report-publisher`, `datadog-service-health`, `datadog-triage`) to the new style; Medha hook only in `datadog-report-publisher` (single choke point all five delegate to)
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
