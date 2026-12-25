#!/usr/bin/env sh
set -e

# --- Paths ---
SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
PROJECT_ROOT=$(dirname "$SCRIPT_DIR")

# --- Report ---
WARNINGS=0
note() { echo "setup: $1"; }
warn() {
  WARNINGS=$((WARNINGS + 1))
  echo "setup: warning: $1" >&2
}

# --- Directories ---
mkdir -p \
  "$PROJECT_ROOT/.agents/skills" \
  "$PROJECT_ROOT/.claude/skills" \
  "$PROJECT_ROOT/.env"

# --- Env files ---
# Empty placeholders only; values are filled in by hand and stay gitignored.
touch \
  "$PROJECT_ROOT/.env/.env" \
  "$PROJECT_ROOT/.env/.env.local"

# --- Claude settings ---
# Turns off the attribution Claude Code adds to commits and pull requests. Values already set
# stay, and a settings file that Git tracks is not written.
SETTINGS="$PROJECT_ROOT/.claude/settings.json"
ATTRIBUTION='{"commit": "", "pr": "", "sessionUrl": false}'
if git -C "$PROJECT_ROOT" ls-files --error-unmatch .claude/settings.json >/dev/null 2>&1; then
  :
elif [ ! -s "$SETTINGS" ]; then
  printf '{\n  "attribution": %s\n}\n' "$ATTRIBUTION" > "$SETTINGS"
elif command -v jq >/dev/null 2>&1; then
  TMP=$(mktemp)
  # commits and pullRequests are not keys of Claude Code; older versions of this script wrote them.
  if jq --argjson off "$ATTRIBUTION" '
    if .attribution == false then . else
      del(.attribution.commits, .attribution.pullRequests)
      | .attribution = $off + (.attribution // {})
    end
  ' "$SETTINGS" > "$TMP"; then
    [ "$(jq -S . "$SETTINGS")" = "$(jq -S . "$TMP")" ] || cat "$TMP" > "$SETTINGS"
  else
    warn "could not read $SETTINGS; left as it is"
  fi
  rm -f "$TMP"
else
  warn "no jq, so attribution in $SETTINGS is not checked"
fi

# --- Session start hook ---
# Claude Code refreshes the project skills when a session starts. The hook is added once: a later
# run finds it by its command and leaves it.
if command -v jq >/dev/null 2>&1; then
  TMP=$(mktemp)
  if jq --arg cmd 'sh "$CLAUDE_PROJECT_DIR/scripts/session-start.sh"' '
    if any(.hooks.SessionStart[]?.hooks[]?; .command == $cmd) then .
    else .hooks.SessionStart += [{matcher: "startup", hooks: [{type: "command", command: $cmd,
      timeout: 120, statusMessage: "Updating project skills"}]}] end
  ' "$SETTINGS" > "$TMP"; then
    [ "$(jq -S . "$SETTINGS")" = "$(jq -S . "$TMP")" ] || cat "$TMP" > "$SETTINGS"
  else
    warn "could not add the SessionStart hook to $SETTINGS; left as it is"
  fi
  rm -f "$TMP"
else
  warn "no jq, so the SessionStart hook is not added to $SETTINGS"
fi

# --- Test artifacts ---
sh "$SCRIPT_DIR/migrate-test-artifacts.sh"

# --- Git hooks ---
# The dashfix hook rejects a commit message with a typographic dash. It comes from the installed
# skill or from the clone of sentimony/skills; an existing hook is never replaced.
HOOKS=$(git -C "$PROJECT_ROOT" rev-parse --path-format=absolute --git-path hooks 2>/dev/null) || HOOKS=
# Git before 2.31 prints the unknown --path-format back instead of failing.
case "$HOOKS" in /*) ;; *) HOOKS= ;; esac
if [ -n "$CI" ]; then
  :
elif [ -z "$HOOKS" ]; then
  warn "no hooks folder from git (no repository, or Git before 2.31), so no commit-msg hook"
elif [ -z "$(git -C "$PROJECT_ROOT" config --get core.hooksPath)" ]; then
  HOOK=
  for SKILLS in "$PROJECT_ROOT/.agents/skills" "$HOME/work/github/sentimony/skills/skills"; do
    [ -n "$HOOK" ] || [ ! -f "$SKILLS/dashfix/scripts/commit-msg" ] || HOOK="$SKILLS/dashfix/scripts/commit-msg"
  done
  if [ -e "$HOOKS/commit-msg" ]; then
    [ -z "$HOOK" ] || cmp -s "$HOOK" "$HOOKS/commit-msg" || warn "the commit-msg hook differs from $HOOK; left as it is"
  elif [ -n "$HOOK" ]; then
    mkdir -p "$HOOKS"
    install -m 755 "$HOOK" "$HOOKS/commit-msg"
    note "installed the commit-msg hook"
  else
    warn "no dashfix skill, so no commit-msg hook; run scripts/skills.sh, then this script again"
  fi
fi

# --- Summary ---
if [ -d "$PROJECT_ROOT/repositories" ]; then
  BROKEN=$(find "$PROJECT_ROOT/repositories" -type l ! -exec test -e {} \; -print)
  [ -z "$BROKEN" ] || warn "links that lead nowhere: $BROKEN"
fi
if [ "$WARNINGS" -eq 0 ]; then note "done"; else note "done, warnings: $WARNINGS"; fi
