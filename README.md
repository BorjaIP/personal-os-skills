# Personal OS Skills

Skills I use every day, in one repo, installed into every agent harness on the machine.

`harnesses.json` says where each harness reads skills. `install.sh` copies them there, `--diff` tells you when a copy drifts. Every install is a copy, never a symlink, so no harness depends on this repo living at a fixed path.

```bash
git clone https://github.com/<your-user>/personal-os-skills.git ~/projects/personal-os-skills
cd ~/projects/personal-os-skills
./install.sh
```

In Claude Code it is also a plugin marketplace: `/plugin marketplace add <your-user>/personal-os-skills`.

## Commands

| | |
|---|---|
| `./install.sh` | interactive: families, then the Obsidian paths |
| `./install.sh --detect` | harnesses here and where each one reads skills |
| `./install.sh --list` | skills by family |
| `./install.sh --diff` | repo vs installed, exit 1 on drift |
| `./install.sh --plan` | what would change, touching nothing |
| `./install.sh --prune` | remove the skills this repo no longer ships |

Without a terminal it refuses to install everything: pass `--all`, `--family` or `--skill`.

## Per machine

The selection is saved in `~/.config/personal-os-skills/skills.env`, so each machine replays its own profile. Home skips what only work needs; a bare `./install.sh` keeps it that way.

```bash
./install.sh --skip-family kubernetes,datadog,ops --skip-skill meet
```

## Third-party skills

`external/catalog.tsv` is a Brewfile: one row per repository, with the skills to take, the license and the harnesses to leave alone. This repo never edits those skills.

```bash
./install.sh --external ponytail
```

It clones into `~/.cache/personal-os-skills/external/<id>`, copies the skills into every detected harness and stamps each copy with `external <id> <sha>`. `--prune` only removes copies marked `repo`, so third-party skills are out of its reach.

## Skills

| Family | Skills |
|---|---|
| engineering | [repo-standards](skills/repo-standards/), [anti-slop-writing](skills/anti-slop-writing/) |
| productivity | [meet](skills/meet/), [capture-insights](skills/capture-insights/), [run](skills/run/), [second-opinion](skills/second-opinion/) |
| harness | [stack-updater](skills/stack-updater/) |
| kubernetes | [k8s-error-analyzer](skills/k8s-error-analyzer/), [k8s-optimizer-cost](skills/k8s-optimizer-cost/) |
| datadog | [datadog-triage](skills/datadog-triage/), [datadog-service-health](skills/datadog-service-health/), [datadog-logs-analyzer](skills/datadog-logs-analyzer/), [datadog-metrics-investigator](skills/datadog-metrics-investigator/), [datadog-report-publisher](skills/datadog-report-publisher/) |
| ops | [create-runbook](skills/create-runbook/) |

## Docs

| | |
|---|---|
| [k8s](docs/k8s.md) | pod failures, cost right-sizing |
| [datadog](docs/datadog.md) | the triage orchestrator and its sub-skills |
| [triage architecture](docs/triage-architecture.md) | how a triage note becomes a runbook |
| [meet](docs/meet.md) | recording, transcription, the Obsidian note |

## Harness tools

`setup.sh` is the menu: it lists the harness tools and the skill families and delegates to the scripts below. `bootstrap-harness.sh` installs the surrounding tooling (Claude Code, Codex, Cursor CLI, Gentle AI, Engram) and writes its global config; it never touches a repository and never installs skills.

```bash
./setup.sh --list                    # tools, external skills, families, with install status
./bootstrap-harness.sh --dry-run     # what it would install
./bootstrap-harness.sh all           # install what is missing, leave what exists
./bootstrap-harness.sh all --update  # review updates one tool at a time
```

Authentication stays manual (`codex --login`, `cursor-agent login`, `claude`).

## Adding a skill

`skills/<name>/SKILL.md`, with `name`, `description` and `metadata.family` in the frontmatter. Then `./install.sh`. If it needs a family of its own, the frontmatter is enough; nothing else lists it.

## License

MIT.
