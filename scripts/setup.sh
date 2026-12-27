#!/usr/bin/env sh
set -e

# --- Paths ---
SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd -P)
PROJECT_ROOT=$(dirname "$SCRIPT_DIR")

# --- Report ---
WARNINGS=0
note() { printf 'setup: %s\n' "$1"; }
warn() {
  WARNINGS=$((WARNINGS + 1))
  printf 'setup: warning: %s\n' "$1" >&2
}

# --- Directories ---
mkdir -p \
  "$PROJECT_ROOT/.agents/skills" \
  "$PROJECT_ROOT/.claude/skills" \
  "$PROJECT_ROOT/.env" || warn "could not create every folder"

# --- Env files ---
# Empty placeholders only; values are filled in by hand and stay gitignored.
for FILE in "$PROJECT_ROOT/.env/.env" "$PROJECT_ROOT/.env/.env.local"; do
  if [ -L "$FILE" ] && [ ! -e "$FILE" ]; then
    warn "$FILE is a link to a missing file; left as it is"
  elif [ ! -e "$FILE" ]; then
    touch "$FILE" || warn "could not create $FILE"
  fi
done

# --- Claude settings ---
# Turns off the attribution Claude Code adds to commits and pull requests. Values already set
# stay (attribution: false hides all of it, like the three keys), and a settings file that Git
# tracks is not written.
SETTINGS="$PROJECT_ROOT/.claude/settings.json"
ATTRIBUTION='{"commit": "", "pr": "", "sessionUrl": false}'
TRACKED=$(git -C "$PROJECT_ROOT" ls-files -- .claude/settings.json 2>/dev/null) || TRACKED=unknown
if [ "$TRACKED" = unknown ] && { [ -e "$PROJECT_ROOT/.git" ] || [ -L "$PROJECT_ROOT/.git" ]; }; then
  warn "git cannot say whether it tracks $SETTINGS; left as it is"
elif [ -n "$TRACKED" ] && [ "$TRACKED" != unknown ]; then
  :
elif [ -L "$PROJECT_ROOT/.claude" ]; then
  warn "$PROJECT_ROOT/.claude is a link, maybe to the global settings; attribution in it is not checked"
elif [ -L "$SETTINGS" ] && [ ! -s "$SETTINGS" ]; then
  warn "$SETTINGS is a link to a missing or empty file; left as it is"
elif ! TMP=$(mktemp -d "$SETTINGS.XXXXXX"); then
  warn "no temporary folder, so attribution in $SETTINGS is not checked"
else
  # The new text is complete in a folder of its own before mv puts it in place. cp -p gives it the
  # mode of the file it replaces.
  if [ ! -s "$SETTINGS" ]; then
    if { [ -e "$SETTINGS" ] && ! { [ -w "$SETTINGS" ] && cp -p "$SETTINGS" "$TMP/new"; }; } ||
      ! printf '{\n  "attribution": %s\n}\n' "$ATTRIBUTION" > "$TMP/new" ||
      ! mv -f "$TMP/new" "$SETTINGS"; then
      warn "could not write $SETTINGS"
    fi
  elif ! command -v jq >/dev/null 2>&1; then
    warn "no jq, so attribution in $SETTINGS is not checked"
  # commits and pullRequests are not keys of Claude Code; older versions of this script wrote them.
  elif ! jq -s --argjson off "$ATTRIBUTION" '
    if length == 1 then .[0] else error("not one JSON value") end
    | if .attribution == false then . else
      del(.attribution.commits, .attribution.pullRequests)
      | .attribution = $off + (.attribution // {})
    end
  ' "$SETTINGS" > "$TMP/json"; then
    warn "could not read $SETTINGS; left as it is"
  elif ! OLD=$(jq -S . "$SETTINGS") || ! NEW=$(jq -S . "$TMP/json"); then
    warn "could not compare $SETTINGS; left as it is"
  elif [ "$OLD" = "$NEW" ]; then
    :
  elif [ -L "$SETTINGS" ] || [ ! -w "$SETTINGS" ]; then
    warn "could not write $SETTINGS: a link or a read-only file; attribution in it is not turned off"
  elif ! { cp -p "$SETTINGS" "$TMP/new" && cat "$TMP/json" > "$TMP/new" && mv -f "$TMP/new" "$SETTINGS"; }; then
    warn "could not write $SETTINGS; left as it is"
  fi
  { rm -f "$TMP/json" "$TMP/new" && rmdir "$TMP"; } || warn "could not delete $TMP"
fi

# --- Session start hook ---
# Claude Code refreshes the project skills when a session starts. The hook is added once: a later
# run finds it by its command and leaves it. The file is written with the limits of the section above.
if [ -L "$PROJECT_ROOT/.claude" ]; then
  warn "$PROJECT_ROOT/.claude is a link; the SessionStart hook in it is not checked"
elif [ "$TRACKED" = unknown ] && { [ -e "$PROJECT_ROOT/.git" ] || [ -L "$PROJECT_ROOT/.git" ]; }; then
  warn "the SessionStart hook in $SETTINGS is not checked"
elif [ -n "$TRACKED" ] && [ "$TRACKED" != unknown ]; then
  :
elif ! command -v jq >/dev/null 2>&1; then
  warn "no jq, so the SessionStart hook is not added to $SETTINGS"
elif ! TMP=$(mktemp -d "$SETTINGS.XXXXXX"); then
  warn "no temporary folder, so the SessionStart hook is not added to $SETTINGS"
else
  if ! jq -s --arg cmd 'sh "$CLAUDE_PROJECT_DIR/scripts/session-start.sh"' '
    if length == 1 then .[0] else error("not one JSON value") end
    | if any(.hooks.SessionStart[]?.hooks[]?; .command == $cmd) then .
    else .hooks.SessionStart += [{matcher: "startup", hooks: [{type: "command", command: $cmd,
      timeout: 120, statusMessage: "Updating project skills"}]}] end
  ' "$SETTINGS" > "$TMP/json"; then
    warn "could not add the SessionStart hook to $SETTINGS; left as it is"
  elif ! OLD=$(jq -S . "$SETTINGS") || ! NEW=$(jq -S . "$TMP/json"); then
    warn "could not compare $SETTINGS; left as it is"
  elif [ "$OLD" = "$NEW" ]; then
    :
  elif [ -L "$SETTINGS" ] || [ ! -w "$SETTINGS" ]; then
    warn "could not write $SETTINGS: a link or a read-only file; the SessionStart hook is not added"
  elif ! { cp -p "$SETTINGS" "$TMP/new" && cat "$TMP/json" > "$TMP/new" && mv -f "$TMP/new" "$SETTINGS"; }; then
    warn "could not write $SETTINGS; the SessionStart hook is not added"
  fi
  { rm -f "$TMP/json" "$TMP/new" && rmdir "$TMP"; } || warn "could not delete $TMP"
fi

# --- Test artifacts ---
sh "$SCRIPT_DIR/migrate-test-artifacts.sh" || warn "could not move the old test artifacts"

# --- Git hooks ---
# The dashfix hook rejects a commit message with a typographic dash. It comes from the installed
# skill or from the clone of sentimony/skills; an existing hook is never replaced.
HOOKS=
# Without a .git of its own the checkout may lie inside another repository: its hooks stay alone.
if [ -e "$PROJECT_ROOT/.git" ]; then
  HOOKS=$(git -C "$PROJECT_ROOT" rev-parse --path-format=absolute --git-path hooks 2>/dev/null) || HOOKS=
fi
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
  if [ -e "$HOOKS/commit-msg" ] || [ -L "$HOOKS/commit-msg" ]; then
    [ -z "$HOOK" ] || cmp -s "$HOOK" "$HOOKS/commit-msg" || warn "the commit-msg hook differs from $HOOK; left as it is"
    { [ -f "$HOOKS/commit-msg" ] && [ -x "$HOOKS/commit-msg" ]; } ||
      warn "the commit-msg hook is not an executable file, so Git ignores it; left as it is"
  elif [ -n "$HOOK" ]; then
    if mkdir -p "$HOOKS" && install -m 755 "$HOOK" "$HOOKS/commit-msg"; then
      note "installed the commit-msg hook"
    else
      warn "could not install the commit-msg hook"
    fi
  else
    warn "no dashfix skill, so no commit-msg hook; run scripts/skills.sh, then this script again"
  fi
elif ! { [ -f "$HOOKS/commit-msg" ] && [ -x "$HOOKS/commit-msg" ]; }; then
  warn "core.hooksPath names $HOOKS, which has no executable commit-msg hook"
fi

# --- Summary ---
if [ -z "$CI" ] && [ -d "$PROJECT_ROOT/repositories" ]; then
  BROKEN=$(find "$PROJECT_ROOT/repositories" -type l ! -exec test -e {} \; -print) ||
    warn "could not check every link in repositories/"
  [ -z "$BROKEN" ] || warn "links that lead nowhere: $BROKEN"
fi
if [ "$WARNINGS" -eq 0 ]; then note "done"; else note "done, warnings: $WARNINGS"; fi
