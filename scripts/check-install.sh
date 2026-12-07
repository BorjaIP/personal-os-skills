#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
INSTALL_SH="$REPO_ROOT/install.sh"

SANDBOX_HOME="$(mktemp -d)"
trap 'rm -rf "$SANDBOX_HOME"' EXIT

export HOME="$SANDBOX_HOME"

fail() {
  echo "FAIL: $*" >&2
  exit 1
}

pass() {
  echo "PASS: $*"
}

SKILL="stack-updater"
DEST="$SANDBOX_HOME/.claude/skills/$SKILL"

"$INSTALL_SH" --skill "$SKILL" --claude-only --no-prompt >"$SANDBOX_HOME/first-install.log" 2>&1 \
  || { cat "$SANDBOX_HOME/first-install.log" >&2; fail "first install of '$SKILL' failed"; }

[[ -e "$DEST" || -L "$DEST" ]] || fail "expected '$DEST' to exist after the first install"
pass "real --claude-only install of '$SKILL' created $DEST"

echo "canary" > "$SANDBOX_HOME/.claude/skills/canary-marker"

"$INSTALL_SH" --skill "$SKILL" --claude-only --no-prompt >"$SANDBOX_HOME/second-install.log" 2>&1 \
  || { cat "$SANDBOX_HOME/second-install.log" >&2; fail "second install (no --force) exited non-zero unexpectedly"; }

[[ -e "$DEST" || -L "$DEST" ]] || fail "re-run without --force deleted '$DEST' — the install_skill() FORCE-check regressed"
[[ -f "$SANDBOX_HOME/.claude/skills/canary-marker" ]] || fail "sibling file in the skills dir vanished across the no-force re-run"
pass "re-running install for '$SKILL' without --force left $DEST and its siblings intact"

echo "ALL CHECKS PASSED (sandbox HOME: $SANDBOX_HOME, now being removed)"
