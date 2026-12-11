#!/usr/bin/env bash
# Install personal skills into every agent harness detected on this machine.
#
# Targets come from harnesses.json: one row per harness, and several harnesses
# can share one directory (Pi and Codex both read ~/.agents/skills). Every
# install is a copy, never a symlink, so no harness depends on this repo
# living at a fixed path. Skills with {{PLACEHOLDER}} tokens are rendered
# during the copy.
#
# Usage:
#   ./install.sh                       # interactive install, prompts for Obsidian paths
#   ./install.sh --detect              # which harnesses are here, and where they read skills
#   ./install.sh --plan                # what would change, touching nothing
#   ./install.sh --diff                # repo vs installed; exit 1 on drift
#   ./install.sh --prune               # remove skills the repo no longer ships
#   ./install.sh --claude-only         # only ~/.claude/skills
#   ./install.sh --cursor-only         # only ~/.cursor/skills
#   ./install.sh --pi-only             # only ~/.agents/skills (Pi + Codex)
#   ./install.sh --hermes-only         # only ~/.hermes/skills/personal-os
#   ./install.sh --enable antigravity  # force a harness the detector cannot see
#   ./install.sh --skip cursor         # ignore a harness even if present
#   ./install.sh --uninstall           # remove entries installed by this script
#   ./install.sh --dry-run             # show actions without performing them
#   ./install.sh --force               # overwrite existing entries without prompting
#   ./install.sh --no-prompt           # never prompt (use existing config or defaults)
#   ./install.sh --reconfigure         # re-run the config prompt even if config exists
#   ./install.sh --vault <path>        # set Obsidian vault path non-interactively
#   ./install.sh --ops-dir <path>      # set Obsidian ops dir non-interactively
#   ./install.sh --list                # print skills grouped by family and exit
#   ./install.sh --family a,b          # install only these families
#   ./install.sh --skip-family a,b     # install everything except these families
#   ./install.sh --skip-skill x,y      # drop individual skills; persisted per machine
#   ./install.sh --external ponytail   # third-party skills from external/catalog.tsv
#   ./install.sh --skill x,y           # install only these skills
#   ./install.sh --all                 # ignore the saved selection, install everything

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILLS_SRC="$REPO_ROOT/skills"

case "${1:-}" in
  --detect|--plan|--diff|--prune)
    exec python3 "$REPO_ROOT/scripts/harness_install.py" "${1#--}" "${@:2}" ;;
esac

CLAUDE_DEST="$HOME/.claude/skills"
# Personal Cursor skills live under ~/.cursor/skills/ (user scope).
# NEVER use ~/.cursor/skills-cursor/ — that path is managed by Cursor for
# built-in skills and user-placed files there can be clobbered.
CURSOR_DEST="$HOME/.cursor/skills"
# Pi reads from the Agent Skills shared location used by several harnesses.
PI_DEST="$HOME/.agents/skills"

# Destinations are discovered from harnesses.json through
# scripts/harness_install.py, so adding a harness is one row, not a new flag.
TARGETS=()          # each entry is "dest<TAB>harness,harness"
ONLY_HARNESSES=""   # comma list from --claude-only / --pi-only / --hermes-only
ENABLE_HARNESSES=""
SKIP_HARNESSES=""

CONFIG_DIR="$HOME/.config/bskills"
if [ ! -d "$CONFIG_DIR" ] && [ -d "$HOME/.config/personal-os-skills" ]; then
  mv "$HOME/.config/personal-os-skills" "$CONFIG_DIR"
fi
CONFIG_FILE="$CONFIG_DIR/config.env"

INSTALL_CLAUDE=1
INSTALL_CURSOR=1
INSTALL_PI=1
ACTION="install"   # install | uninstall
DRY_RUN=0
FORCE=0
PROMPT=1
RECONFIGURE=0

CLI_VAULT=""
CLI_OPS_DIR=""

LIST_ONLY=0
OPT_ALL=0
OPT_EXTERNAL=""   # third-party ids from external/catalog.tsv
OPT_FAMILIES=""
OPT_SKIP_FAMILIES=""
OPT_SKIP_SKILLS=""
OPT_SKILLS=""
SKILL_FAMILIES=""   # saved selection ("all" or comma-separated families)
SKILL_SKIP=""       # saved skill exclusions, per machine
SKILL_SKIP_FAMILIES=""  # saved family exclusions, per machine
SKILLS_CONFIG_FILE="$CONFIG_DIR/skills.env"

color() { if [[ -t 1 ]]; then printf "\033[%sm%s\033[0m" "$1" "$2"; else printf "%s" "$2"; fi; }
info() { echo "$(color "1;34" "==>") $*"; }
warn() { echo "$(color "1;33" "!! ") $*" >&2; }
err()  { echo "$(color "1;31" "xx ") $*" >&2; }

usage() {
  sed -n '2,25p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
  exit "${1:-0}"
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --claude-only) ONLY_HARNESSES="${ONLY_HARNESSES:+$ONLY_HARNESSES,}claude-code" ;;
    --cursor-only) ONLY_HARNESSES="${ONLY_HARNESSES:+$ONLY_HARNESSES,}cursor" ;;
    --pi-only)     ONLY_HARNESSES="${ONLY_HARNESSES:+$ONLY_HARNESSES,}pi" ;;
    --hermes-only) ONLY_HARNESSES="${ONLY_HARNESSES:+$ONLY_HARNESSES,}hermes" ;;
    --enable)      shift; ENABLE_HARNESSES="${1:-}" ;;
    --skip)        shift; SKIP_HARNESSES="${1:-}" ;;
    --no-pi)       SKIP_HARNESSES="${SKIP_HARNESSES:+$SKIP_HARNESSES,}pi" ;;
    --uninstall)   ACTION="uninstall" ;;
    --dry-run)     DRY_RUN=1 ;;
    --force)       FORCE=1 ;;
    --no-prompt)   PROMPT=0 ;;
    --reconfigure) RECONFIGURE=1 ;;
    --vault)       shift; CLI_VAULT="${1:-}" ;;
    --ops-dir)     shift; CLI_OPS_DIR="${1:-}" ;;
    --list)        LIST_ONLY=1 ;;
    --all)         OPT_ALL=1 ;;
    --family)      shift; OPT_FAMILIES="${1:-}" ;;
    --skip-family) shift; OPT_SKIP_FAMILIES="${1:-}" ;;
    --skip-skill)  shift; OPT_SKIP_SKILLS="${OPT_SKIP_SKILLS:+$OPT_SKIP_SKILLS,}${1:-}" ;;
    --skill)       shift; OPT_SKILLS="${1:-}" ;;
    --external)    shift; OPT_EXTERNAL="${OPT_EXTERNAL:+$OPT_EXTERNAL,}${1:-}" ;;
    -h|--help)     usage 0 ;;
    *)             err "Unknown argument: $1"; usage 1 ;;
  esac
  shift
done

run() {
  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "    [dry-run] $*"
  else
    eval "$@"
  fi
}

# ---------------------------------------------------------------------------
# Harness detection: install only where the harness exists, report the rest.
# ---------------------------------------------------------------------------

harness_present() { # $1=cli binary  $2=user config dir
  command -v "$1" >/dev/null 2>&1 || [[ -d "$2" ]]
}

# Ask the registry which directories this machine should receive.
detect_targets() {
  local args=(targets)
  [[ -n "$ONLY_HARNESSES"   ]] && args+=(--only "$ONLY_HARNESSES")
  [[ -n "$ENABLE_HARNESSES" ]] && args+=(--enable "$ENABLE_HARNESSES")
  [[ -n "$SKIP_HARNESSES"   ]] && args+=(--skip "$SKIP_HARNESSES")

  local line
  while IFS= read -r line; do
    [[ -n "$line" ]] && TARGETS+=("$line")
  done < <(python3 "$REPO_ROOT/scripts/harness_install.py" "${args[@]}")

  if [[ ${#TARGETS[@]} -eq 0 ]]; then
    warn "No supported harness detected; nothing to install."
    warn "Force one with --enable <harness> (antigravity, cursor, hermes)."
    exit 0
  fi
  local t
  for t in "${TARGETS[@]}"; do
    info "target ${t#*$'\t'} -> ${t%%$'\t'*}"
  done
}

[[ "$ACTION" == "install" && "$LIST_ONLY" -eq 0 ]] && detect_targets

# ---------------------------------------------------------------------------
# Configuration (Obsidian paths)
# ---------------------------------------------------------------------------

OBSIDIAN_VAULT=""
OBSIDIAN_OPS_DIR=""
K8S_ANALYSES_DIR=""
K8S_COST_ANALYSES_DIR=""
DATADOG_ANALYSES_DIR=""
DATADOG_TRIAGE_DIR=""
SENTRY_ANALYSES_DIR=""
INCIDENTS_DIR=""
RUNBOOKS_DIR=""
MEETINGS_DIR=""
TRANSCRIPTIONS_DIR=""
RAYCAST_SCRIPTS_DIR=""

load_config() {
  [[ -f "$CONFIG_FILE" ]] || return 0
  # shellcheck disable=SC1090
  source "$CONFIG_FILE"
}

save_config() {
  run "mkdir -p \"$CONFIG_DIR\""
  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "    [dry-run] write config to $CONFIG_FILE"
    return
  fi
  cat > "$CONFIG_FILE" <<EOF
# Managed by bskills/install.sh
# Regenerate with: ./install.sh --reconfigure
OBSIDIAN_VAULT="$OBSIDIAN_VAULT"
OBSIDIAN_OPS_DIR="$OBSIDIAN_OPS_DIR"
K8S_ANALYSES_DIR="$K8S_ANALYSES_DIR"
K8S_COST_ANALYSES_DIR="$K8S_COST_ANALYSES_DIR"
DATADOG_ANALYSES_DIR="$DATADOG_ANALYSES_DIR"
DATADOG_TRIAGE_DIR="$DATADOG_TRIAGE_DIR"
SENTRY_ANALYSES_DIR="$SENTRY_ANALYSES_DIR"
INCIDENTS_DIR="$INCIDENTS_DIR"
RUNBOOKS_DIR="$RUNBOOKS_DIR"
MEETINGS_DIR="$MEETINGS_DIR"
TRANSCRIPTIONS_DIR="$TRANSCRIPTIONS_DIR"
RAYCAST_SCRIPTS_DIR="$RAYCAST_SCRIPTS_DIR"
EOF
  info "Saved config to $CONFIG_FILE"
}

derive_paths() {
  if [[ -n "$OBSIDIAN_VAULT" && -z "$OBSIDIAN_OPS_DIR" ]]; then
    OBSIDIAN_OPS_DIR="$OBSIDIAN_VAULT/ops"
  fi
  if [[ -n "$OBSIDIAN_OPS_DIR" ]]; then
    K8S_ANALYSES_DIR="${K8S_ANALYSES_DIR:-$OBSIDIAN_OPS_DIR/k8s}"
    K8S_COST_ANALYSES_DIR="${K8S_COST_ANALYSES_DIR:-$OBSIDIAN_OPS_DIR/k8s-cost}"
    DATADOG_ANALYSES_DIR="${DATADOG_ANALYSES_DIR:-$OBSIDIAN_OPS_DIR/datadog}"
    DATADOG_TRIAGE_DIR="${DATADOG_TRIAGE_DIR:-$OBSIDIAN_OPS_DIR/datadog/triage}"
    SENTRY_ANALYSES_DIR="${SENTRY_ANALYSES_DIR:-$OBSIDIAN_OPS_DIR/sentry}"
    INCIDENTS_DIR="${INCIDENTS_DIR:-$OBSIDIAN_OPS_DIR/incidents}"
    RUNBOOKS_DIR="${RUNBOOKS_DIR:-$OBSIDIAN_OPS_DIR/runbooks}"
  fi
  if [[ -n "$OBSIDIAN_VAULT" ]]; then
    MEETINGS_DIR="${MEETINGS_DIR:-$OBSIDIAN_VAULT/meetings/notes}"
    TRANSCRIPTIONS_DIR="${TRANSCRIPTIONS_DIR:-$OBSIDIAN_VAULT/meetings/transcriptions}"
  fi
  # Default Raycast scripts dir (macOS)
  if [[ -z "$RAYCAST_SCRIPTS_DIR" ]]; then
    local raycast_default="$HOME/Library/Application Support/Raycast/scripts"
    if [[ -d "$raycast_default" ]]; then
      RAYCAST_SCRIPTS_DIR="$raycast_default"
    fi
  fi
}

prompt_config() {
  echo
  info "Obsidian integration (optional — press Enter to skip)"
  echo "    Skills that generate analyses will write into \$OBSIDIAN_OPS_DIR/<source>"
  echo "    instead of a local ./docs/error_analyses/ folder."
  echo

  local default_vault="${OBSIDIAN_VAULT:-$HOME/pkm/pkm}"
  local prompt_vault
  read -rp "  Obsidian vault path [$default_vault] (empty = skip Obsidian): " prompt_vault
  if [[ -z "$prompt_vault" && -z "$OBSIDIAN_VAULT" ]]; then
    prompt_vault="$default_vault"
  elif [[ -z "$prompt_vault" ]]; then
    prompt_vault="$OBSIDIAN_VAULT"
  fi

  if [[ "$prompt_vault" == "-" || "$prompt_vault" == "none" || "$prompt_vault" == "skip" ]]; then
    OBSIDIAN_VAULT=""
    OBSIDIAN_OPS_DIR=""
    info "Skipping Obsidian integration"
    return
  fi

  if [[ ! -d "$prompt_vault" ]]; then
    warn "Vault dir '$prompt_vault' does not exist yet — it will be created on demand."
  fi
  OBSIDIAN_VAULT="$prompt_vault"

  local default_ops="${OBSIDIAN_OPS_DIR:-$OBSIDIAN_VAULT/ops}"
  local prompt_ops
  read -rp "  Obsidian ops dir  [$default_ops]: " prompt_ops
  OBSIDIAN_OPS_DIR="${prompt_ops:-$default_ops}"
}

configure() {
  load_config

  [[ -n "$CLI_VAULT"   ]] && OBSIDIAN_VAULT="$CLI_VAULT"
  [[ -n "$CLI_OPS_DIR" ]] && OBSIDIAN_OPS_DIR="$CLI_OPS_DIR"

  local has_any_config=0
  [[ -n "$OBSIDIAN_VAULT" || -n "$OBSIDIAN_OPS_DIR" ]] && has_any_config=1

  if [[ "$PROMPT" -eq 1 && ( "$has_any_config" -eq 0 || "$RECONFIGURE" -eq 1 ) ]]; then
    prompt_config
  fi

  derive_paths

  if [[ -n "$OBSIDIAN_VAULT" ]]; then
    info "Obsidian vault:    $OBSIDIAN_VAULT"
    info "Obsidian ops dir:  $OBSIDIAN_OPS_DIR"
    save_config
  else
    warn "No Obsidian vault configured. Placeholders will fall back to ./docs/error_analyses"
    K8S_ANALYSES_DIR="${K8S_ANALYSES_DIR:-./docs/error_analyses}"
    K8S_COST_ANALYSES_DIR="${K8S_COST_ANALYSES_DIR:-./docs/cost_analyses}"
    DATADOG_ANALYSES_DIR="${DATADOG_ANALYSES_DIR:-./docs/datadog_analyses}"
    DATADOG_TRIAGE_DIR="${DATADOG_TRIAGE_DIR:-./docs/datadog_analyses/triage}"
    SENTRY_ANALYSES_DIR="${SENTRY_ANALYSES_DIR:-./docs/sentry_analyses}"
    INCIDENTS_DIR="${INCIDENTS_DIR:-./docs/incidents}"
    RUNBOOKS_DIR="${RUNBOOKS_DIR:-./docs/runbooks}"
  fi
}

# ---------------------------------------------------------------------------
# Placeholder rendering
# ---------------------------------------------------------------------------

# Variables to expose as placeholders. Add new ones here + in save_config().
PLACEHOLDER_VARS=(
  OBSIDIAN_VAULT
  OBSIDIAN_OPS_DIR
  K8S_ANALYSES_DIR
  K8S_COST_ANALYSES_DIR
  DATADOG_ANALYSES_DIR
  DATADOG_TRIAGE_DIR
  SENTRY_ANALYSES_DIR
  INCIDENTS_DIR
  RUNBOOKS_DIR
  MEETINGS_DIR
  TRANSCRIPTIONS_DIR
  RAYCAST_SCRIPTS_DIR
)

dir_has_placeholders() { # $1=dir
  local dir="$1"
  grep -rlE '\{\{[A-Z0-9_]+\}\}' "$dir" >/dev/null 2>&1
}

render_file() { # $1=src $2=dst
  local src="$1" dst="$2"
  local tmp
  tmp="$(mktemp)"
  cp "$src" "$tmp"
  local var val
  for var in "${PLACEHOLDER_VARS[@]}"; do
    val="${!var:-}"
    # escape for sed replacement
    local esc="${val//\\/\\\\}"
    esc="${esc//|/\\|}"
    esc="${esc//&/\\&}"
    sed "s|{{${var}}}|${esc}|g" "$tmp" > "$tmp.out"
    mv "$tmp.out" "$tmp"
  done
  mv "$tmp" "$dst"
}

render_skill_dir() { # $1=src_dir $2=dst_dir
  local src="$1" dst="$2"
  run "mkdir -p \"$dst\""
  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "    [dry-run] render-copy $src -> $dst (with placeholder substitution)"
    return
  fi
  # Copy structure first
  (cd "$src" && find . -type d) | while read -r d; do
    mkdir -p "$dst/$d"
  done
  # Copy/render files
  (cd "$src" && find . -type f) | while read -r f; do
    local rel="${f#./}"
    # Substitute text-ish files; skip binaries
    if file "$src/$rel" | grep -qE 'text|ASCII|UTF-8|Unicode|empty'; then
      render_file "$src/$rel" "$dst/$rel"
      # Preserve executable bit
      if [[ -x "$src/$rel" ]]; then chmod +x "$dst/$rel"; fi
    else
      cp -p "$src/$rel" "$dst/$rel"
    fi
  done
}

# ---------------------------------------------------------------------------
# Install / uninstall single skill
# ---------------------------------------------------------------------------

install_skill() { # $1=src_dir $2=dest_root $3=skill_name
  local src="$1" dest_root="$2" name="$3"
  local dest="$dest_root/$name"
  local needs_render=0
  dir_has_placeholders "$src" && needs_render=1

  run "mkdir -p \"$dest_root\""

  if [[ -e "$dest" || -L "$dest" ]]; then
    if [[ "$FORCE" -eq 1 ]]; then
      run "rm -rf \"$dest\""
    else
      if [[ -L "$dest" ]] && [[ "$(readlink "$dest")" == "$src" ]]; then
        info "  - $name already linked, skipping"
        return
      else
        warn "  - $dest exists; use --force to overwrite"
        return
      fi
    fi
  fi

  if [[ "$needs_render" -eq 1 ]]; then
    render_skill_dir "$src" "$dest"
    info "  + rendered   $name -> $dest (placeholders substituted)"
  else
    run "cp -R \"$src\" \"$dest\""
    info "  + copied     $name -> $dest"
  fi
  # Provenance marker: "repo" copies are the ones prune may remove.
  run "printf repo > \"$dest/.personal-os-skill\""
}

install_external() { # $1=id from external/catalog.tsv columns: id source skills license description skip
  local id="$1" row src skills skip cache sha name t dest hs h sdir
  row="$(awk -F'\t' -v id="$id" '$1==id' "$REPO_ROOT/external/catalog.tsv")"
  if [[ -z "$row" ]]; then warn "  - external '$id' is not in external/catalog.tsv"; return; fi
  src="$(cut -f2 <<<"$row")"; skills="$(cut -f3 <<<"$row")"; skip="$(cut -f6 <<<"$row")"
  cache="${XDG_CACHE_HOME:-$HOME/.cache}/bskills/external/$id"
  if [[ -d "$cache/.git" ]]; then
    run "git -C \"$cache\" fetch -q --depth 1 origin && git -C \"$cache\" reset -q --hard FETCH_HEAD"
  else
    run "git clone -q --depth 1 \"https://github.com/$src\" \"$cache\""
  fi
  sha="$(git -C "$cache" rev-parse --short HEAD 2>/dev/null || echo unknown)"
  [[ "$skills" == "*" ]] && skills="$(cd "$cache/skills" 2>/dev/null && ls -d */ | tr -d / | paste -sd,)"
  info "External $id ($src @ $sha): $skills"
  for name in ${skills//,/ }; do
    sdir="$cache/skills"; [[ -d "$sdir/$name" ]] || sdir="$cache"
    if [[ ! -f "$sdir/$name/SKILL.md" ]]; then warn "  - $id has no skill '$name'"; continue; fi
    for t in "${TARGETS[@]}"; do
      dest="${t%%$'\t'*}"; hs="${t#*$'\t'}"
      for h in ${hs//,/ }; do
        [[ -n "$skip" ]] && in_list "$h" "$skip" && continue 2
      done
      if [[ -e "$dest/$name" && "$FORCE" -ne 1 ]]; then
        warn "  - $dest/$name exists; use --force to overwrite"
        continue
      fi
      run "rm -rf \"$dest/$name\""
      run "cp -R \"$sdir/$name\" \"$dest/$name\""
      run "printf 'external %s %s' \"$id\" \"$sha\" > \"$dest/$name/.personal-os-skill\""
      info "  + external   $name -> $dest"
    done
  done
}

uninstall_skill() { # $1=dest_root $2=skill_name $3=expected_src
  local dest_root="$1" name="$2" expected_src="$3"
  local dest="$dest_root/$name"

  if [[ ! -e "$dest" && ! -L "$dest" ]]; then
    return
  fi

  if [[ -L "$dest" ]]; then
    local target
    target="$(readlink "$dest")"
    if [[ "$target" == "$expected_src" || "$FORCE" -eq 1 ]]; then
      run "rm \"$dest\""
      info "  - removed symlink $dest"
    else
      warn "  - $dest is a symlink pointing elsewhere ($target); use --force to remove"
    fi
  else
    if [[ "$FORCE" -eq 1 ]]; then
      run "rm -rf \"$dest\""
      info "  - removed directory $dest"
    else
      warn "  - $dest is not a symlink (probably a rendered copy); use --force to remove"
    fi
  fi
}

# ---------------------------------------------------------------------------
# Materialise Obsidian ops tree (only during install, when vault configured)
# ---------------------------------------------------------------------------

bootstrap_meetings_tree() {
  [[ -z "$OBSIDIAN_VAULT" ]] && return 0
  [[ "$ACTION" == "uninstall" ]] && return 0

  run "mkdir -p \"$MEETINGS_DIR\""
  run "mkdir -p \"$TRANSCRIPTIONS_DIR\""

  # Install Obsidian Templater template for meetings
  local template_src="$SKILLS_SRC/meet/vault/templates/meeting.md"
  local templates_dir="$OBSIDIAN_VAULT/templates"
  if [[ -f "$template_src" ]]; then
    run "mkdir -p \"$templates_dir\""
    if [[ "$DRY_RUN" -eq 1 ]]; then
      echo "    [dry-run] install meeting template -> $templates_dir/meeting.md"
    else
      cp "$template_src" "$templates_dir/meeting.md"
      info "Installed meeting template -> $templates_dir/meeting.md"
    fi
  fi

  # Install Raycast scripts if Raycast dir is configured
  if [[ -n "$RAYCAST_SCRIPTS_DIR" ]]; then
    local raycast_src="$SKILLS_SRC/meet/raycast"
    if [[ -d "$raycast_src" ]]; then
      run "mkdir -p \"$RAYCAST_SCRIPTS_DIR\""
      if [[ "$DRY_RUN" -eq 1 ]]; then
        echo "    [dry-run] install Raycast scripts -> $RAYCAST_SCRIPTS_DIR"
      else
        for script in "$raycast_src"/*.sh; do
          [[ -f "$script" ]] || continue
          local dest_script="$RAYCAST_SCRIPTS_DIR/$(basename "$script")"
          render_file "$script" "$dest_script"
          chmod +x "$dest_script"
          info "Installed Raycast script -> $dest_script"
        done
      fi
    fi
  else
    warn "Raycast scripts dir not found — skipping Raycast integration."
    warn "Set RAYCAST_SCRIPTS_DIR in $CONFIG_FILE or in your Raycast settings."
  fi
}

bootstrap_ops_tree() {
  [[ -z "$OBSIDIAN_OPS_DIR" ]] && return 0
  [[ "$ACTION" == "uninstall" ]] && return 0

  local dirs=(
    "$K8S_ANALYSES_DIR"
    "$K8S_COST_ANALYSES_DIR"
    "$DATADOG_ANALYSES_DIR"
    "$DATADOG_TRIAGE_DIR"
    "$SENTRY_ANALYSES_DIR"
    "$INCIDENTS_DIR"
    "$RUNBOOKS_DIR"
  )
  for d in "${dirs[@]}"; do
    run "mkdir -p \"$d\""
  done

  local index="$OBSIDIAN_OPS_DIR/_index.md"
  if [[ ! -e "$index" && "$DRY_RUN" -ne 1 ]]; then
    cat > "$index" <<'EOF'
---
title: Ops / Triage Index
tags: [ops, moc]
---

# Ops / Triage Index

Entry point for all ops artifacts (triage, analyses, incidents, runbooks).
See `bskills/docs/triage-architecture.md` for the full workflow.

## Recent analyses (Dataview)

```dataview
TABLE file.ctime AS Created, source, env, severity, status
FROM "ops"
WHERE source
SORT file.ctime DESC
LIMIT 20
```

## Open triage

```dataview
TABLE file.ctime AS Created, source, severity
FROM "ops"
WHERE status = "open"
SORT severity DESC, file.ctime DESC
```
EOF
    info "Created $index"
  fi
}

# ---------------------------------------------------------------------------
# Skill selection (families)
# ---------------------------------------------------------------------------

FAMILY_ORDER=(kubernetes datadog ops engineering productivity harness other)

skill_family() { # $1=skill name; the family lives in the skill's own frontmatter
  local md="$SKILLS_SRC/$1/SKILL.md" fam=""
  [[ -f "$md" ]] && fam="$(awk -F': *' '/^  family:/ {gsub(/["'"'"']/, "", $2); print $2; exit}' "$md")"
  echo "${fam:-other}"
}

in_list() { case ",$2," in *",$1,"*) return 0 ;; *) return 1 ;; esac; }

skill_selected() { # $1=skill name
  local fam wanted skips
  fam="$(skill_family "$1")"
  local skips skip_fams
  skips="$OPT_SKIP_SKILLS${OPT_SKIP_SKILLS:+${SKILL_SKIP:+,}}$SKILL_SKIP"
  skip_fams="$OPT_SKIP_FAMILIES${OPT_SKIP_FAMILIES:+${SKILL_SKIP_FAMILIES:+,}}$SKILL_SKIP_FAMILIES"
  if [[ -n "$OPT_SKILLS" ]]; then in_list "$1" "$OPT_SKILLS"; return; fi
  if [[ -n "$skips" ]] && in_list "$1" "$skips"; then return 1; fi
  if [[ -n "$skip_fams" ]] && in_list "$fam" "$skip_fams"; then return 1; fi
  wanted="$OPT_FAMILIES"
  [[ -z "$wanted" && "$OPT_ALL" -eq 0 ]] && wanted="$SKILL_FAMILIES"
  [[ -z "$wanted" || "$wanted" == "all" ]] || in_list "$fam" "$wanted"
}

# Families that actually contain skills, in display order.
present_families() {
  local fam path n
  for fam in "${FAMILY_ORDER[@]}"; do
    for path in "${SKILLS[@]}"; do
      n="$(basename "$path")"
      [[ -f "$path/SKILL.md" && "$(skill_family "$n")" == "$fam" ]] && { echo "$fam"; break; }
    done
  done
  return 0  # last test may be false; pipefail would abort callers
}

print_catalog() { # marks selection state when $1=marks
  local fam path n mark
  while IFS= read -r fam; do
    echo "  $fam"
    for path in "${SKILLS[@]}"; do
      n="$(basename "$path")"
      [[ -f "$path/SKILL.md" && "$(skill_family "$n")" == "$fam" ]] || continue
      mark=" "
      if [[ "${1:-}" == "marks" ]]; then skill_selected "$n" && mark="x" || mark=" "; fi
      if [[ "${1:-}" == "marks" ]]; then echo "    [$mark] $n"; else echo "    - $n"; fi
    done
  done < <(present_families)
}

validate_selection() {
  local item fams skills
  fams="$(present_families | tr '\n' ',')"
  skills="$(for p in "${SKILLS[@]}"; do basename "$p"; done | tr '\n' ',')"
  for item in ${OPT_FAMILIES//,/ } ${OPT_SKIP_FAMILIES//,/ }; do
    in_list "$item" "$fams" || { err "Unknown family '$item'. Available: ${fams%,}"; exit 1; }
  done
  for item in ${OPT_SKILLS//,/ }; do
    in_list "$item" "$skills" || { err "Unknown skill '$item'. Run ./install.sh --list"; exit 1; }
  done
}

save_skill_selection() {
  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "    [dry-run] save skill selection ($SKILL_FAMILIES) to $SKILLS_CONFIG_FILE"
    return
  fi
  mkdir -p "$CONFIG_DIR"
  printf '# Managed by bskills/install.sh\nSKILL_FAMILIES="%s"\nSKILL_SKIP="%s"\nSKILL_SKIP_FAMILIES="%s"\n' "$SKILL_FAMILIES" "${OPT_SKIP_SKILLS:-$SKILL_SKIP}" "${OPT_SKIP_FAMILIES:-$SKILL_SKIP_FAMILIES}" > "$SKILLS_CONFIG_FILE"
  info "Saved skill selection to $SKILLS_CONFIG_FILE"
}

prompt_skill_families() {
  local fams=() fam i=1 answer token chosen=()
  while IFS= read -r fam; do fams+=("$fam"); done < <(present_families)

  echo
  info "Choose which skill families to install"
  for fam in "${fams[@]}"; do
    echo "  $i) $fam: $(for p in "${SKILLS[@]}"; do n="$(basename "$p")"; [[ "$(skill_family "$n")" == "$fam" ]] && printf '%s ' "$n"; done)"
    i=$((i + 1))
  done
  read -rp "  Numbers or names, comma-separated (Enter = all): " answer
  if [[ -z "$answer" || "$answer" == "all" ]]; then
    SKILL_FAMILIES="all"
  else
    for token in ${answer//,/ }; do
      if [[ "$token" =~ ^[0-9]+$ && "$token" -ge 1 && "$token" -le ${#fams[@]} ]]; then
        chosen+=("${fams[$((token - 1))]}")
      elif in_list "$token" "$(IFS=,; echo "${fams[*]}")"; then
        chosen+=("$token")
      else
        err "Unknown family '$token'"; exit 1
      fi
    done
    SKILL_FAMILIES="$(IFS=,; echo "${chosen[*]}")"
  fi
  save_skill_selection
}

select_skills() {
  # shellcheck disable=SC1090
  [[ -f "$SKILLS_CONFIG_FILE" ]] && source "$SKILLS_CONFIG_FILE"
  validate_selection

  local has_flags=0
  [[ -n "$OPT_FAMILIES$OPT_SKIP_FAMILIES$OPT_SKILLS$OPT_SKIP_SKILLS" || "$OPT_ALL" -eq 1 ]] && has_flags=1

  if [[ "$has_flags" -eq 0 && "$PROMPT" -eq 1 && -t 0 && ( -z "$SKILL_FAMILIES" || "$RECONFIGURE" -eq 1 ) ]]; then
    prompt_skill_families
  fi

  # No terminal (agent, CI) and nothing chosen: never install everything by default.
  if [[ "$has_flags" -eq 0 && -z "$SKILL_FAMILIES" ]]; then
    err "No skill selection. Choose with --family, --skip-family, --skill or --all."
    echo "    Families: $(present_families | tr '\n' ' ')" >&2
    echo "    Details:  ./install.sh --list" >&2
    exit 2
  fi

  # Persist an explicit selection so plain ./install.sh replays it on this machine.
  if [[ "$has_flags" -eq 1 && -z "$OPT_SKILLS" ]]; then
    SKILL_FAMILIES="${OPT_FAMILIES:-all}"
    save_skill_selection
  fi
}

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------

if [[ ! -d "$SKILLS_SRC" ]]; then
  err "skills/ directory not found at $SKILLS_SRC"
  exit 1
fi

SKILLS=()
while IFS= read -r line; do
  SKILLS+=("$line")
done < <(find "$SKILLS_SRC" -mindepth 1 -maxdepth 1 -type d | sort)

if [[ ${#SKILLS[@]} -eq 0 ]]; then
  warn "No skills found in $SKILLS_SRC"
  exit 0
fi

if [[ "$LIST_ONLY" -eq 1 ]]; then
  info "Skills by family"
  print_catalog
  exit 0
fi

if [[ "$ACTION" == "install" ]]; then
  select_skills
fi

configure

bootstrap_ops_tree
bootstrap_meetings_tree

if [[ -n "$OPT_EXTERNAL" && "$ACTION" == "install" ]]; then
  for id in ${OPT_EXTERNAL//,/ }; do install_external "$id"; done
  exit 0
fi

if [[ "$ACTION" == "install" ]]; then
  info "Skills to install ([x] = selected)"
  print_catalog marks
fi

info "Repo root: $REPO_ROOT"
info "Action:    $ACTION"
[[ "$DRY_RUN" -eq 1 ]] && info "Dry run:   yes"

for skill_path in "${SKILLS[@]}"; do
  skill_name="$(basename "$skill_path")"

  if [[ ! -f "$skill_path/SKILL.md" ]]; then
    warn "Skipping '$skill_name' (no SKILL.md found)"
    continue
  fi

  if [[ "$ACTION" == "install" ]]; then
    if ! skill_selected "$skill_name"; then
      for t in "${TARGETS[@]}"; do
        stale="${t%%$'\t'*}/$skill_name"
        if [[ -f "$stale/.personal-os-skill" ]]; then
          run "rm -rf \"$stale\""
          info "  - removed    $stale (not selected here)"
        fi
      done
      continue
    fi
    info "Installing $skill_name"
    for t in "${TARGETS[@]}"; do
      install_skill "$skill_path" "${t%%$'\t'*}" "$skill_name"
    done
  else
    info "Uninstalling $skill_name"
    for t in "${TARGETS[@]}"; do
      uninstall_skill "${t%%$'\t'*}" "$skill_name" "$skill_path"
    done
  fi
done

info "Done."
