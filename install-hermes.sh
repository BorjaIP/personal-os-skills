#!/usr/bin/env bash
# Install the skills into Hermes Agent's user skill directory.
#
# Hermes loads every directory under ~/.hermes/skills that contains a SKILL.md,
# so a symlink is enough: edits in this repo are live without reinstalling.
#
# Usage:
#   ./install-hermes.sh                 # symlink every skill (except _shared)
#   ./install-hermes.sh repo-standards  # only these skills
#   ./install-hermes.sh --copy          # copy instead of symlink
#   ./install-hermes.sh --uninstall     # remove what this script installed
#   ./install-hermes.sh --dry-run       # show actions only
set -Eeuo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILLS_SRC="$REPO_ROOT/skills"
CATEGORY="personal-os"
DEST_ROOT="${HERMES_SKILLS:-$HOME/.hermes/skills}/$CATEGORY"

MODE="link"
DRY_RUN=0
WANTED=()

for arg in "$@"; do
  case "$arg" in
    --copy)      MODE="copy" ;;
    --uninstall) MODE="uninstall" ;;
    --dry-run)   DRY_RUN=1 ;;
    -h|--help)   sed -n '2,12p' "$0"; exit 0 ;;
    -*)          echo "unknown option: $arg" >&2; exit 1 ;;
    *)           WANTED+=("$arg") ;;
  esac
done

run() {
  if [[ $DRY_RUN -eq 1 ]]; then echo "  [dry-run] $*"; else eval "$@"; fi
}

selected() {
  [[ ${#WANTED[@]} -eq 0 ]] && return 0
  local n
  for n in "${WANTED[@]}"; do [[ "$n" == "$1" ]] && return 0; done
  return 1
}

case "$MODE" in
  uninstall)
    [[ -d "$DEST_ROOT" ]] || { echo "nothing installed in $DEST_ROOT"; exit 0; }
    for d in "$DEST_ROOT"/*; do
      [[ -e "$d" || -L "$d" ]] || continue
      n="$(basename "$d")"
      selected "$n" || continue
      run "rm -rf \"$d\""
      echo "removed $n"
    done
    rmdir "$DEST_ROOT" 2>/dev/null || true
    exit 0
    ;;
esac

[[ -d "$SKILLS_SRC" ]] || { echo "skills/ not found at $SKILLS_SRC" >&2; exit 1; }
run "mkdir -p \"$DEST_ROOT\""

count=0
for src in "$SKILLS_SRC"/*/; do
  src="${src%/}"
  name="$(basename "$src")"
  [[ "$name" == "_shared" ]] && continue
  [[ -f "$src/SKILL.md" ]] || continue
  selected "$name" || continue
  run "rm -rf \"$DEST_ROOT/$name\""
  if [[ "$MODE" == "copy" ]]; then
    run "cp -R \"$src\" \"$DEST_ROOT/$name\""
  else
    run "ln -s \"$src\" \"$DEST_ROOT/$name\""
  fi
  echo "$MODE $name -> $DEST_ROOT/$name"
  count=$((count + 1))
done

echo "$count skill(s) in $DEST_ROOT"
