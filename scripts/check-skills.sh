#!/usr/bin/env sh
set -e
dir="$(dirname "$0")"

sources="$dir/skills.sh"

enabled="$(awk '
  inblock && /^[[:space:]]*[A-Za-z0-9._-]+[[:space:]]*\\$/ { print $1; next }
  inblock && /^[[:space:]]*\\ [A-Za-z0-9._-]+[[:space:]]*\\$/ { next }
  inblock && /^[[:space:]]*\\$/ { next }
  { inblock = 0 }
  /^[[:space:]]*#/ { next }
  /(^|[[:space:]])skl-x (add|sln) .* -s \\$/ { inblock = 1 }
' "$sources" | sort -u)"

kept="$(awk '
  /^[[:space:]]*#/ { next }
  /(^|[[:space:]])skl-x rm \. / {
    k = 0
    for (i = 1; i <= NF; i++) {
      if ($i == "-x") { k = 1; continue }
      if ($i ~ /^-/) { k = 0; continue }
      if (k) print $i
    }
  }
' "$sources" | sort -u)"

if [ -z "$enabled" ]; then
  echo "no enabled skills found in $sources" >&2
  exit 1
fi

if [ "$1" = "--list" ]; then
  echo "$enabled"
  exit 0
fi

status=0
for root in .claude/skills .agents/skills; do
  installed="$(find "$root" -mindepth 1 -maxdepth 1 2>/dev/null | sed 's|.*/||' | sort -u)"
  if [ "$1" = "--removed" ]; then
    for skill in $enabled; do
      if [ -e "$root/$skill" ] || [ -L "$root/$skill" ]; then
        echo "$root/$skill still exists"
        status=1
      fi
    done
    continue
  fi
  for skill in $enabled; do
    if [ ! -f "$root/$skill/SKILL.md" ]; then
      echo "$root/$skill/SKILL.md is missing"
      status=1
    fi
  done
  for skill in $installed; do
    if ! echo "$enabled" | grep -qxF "$skill" && ! echo "$kept" | grep -qxF "$skill"; then
      echo "$root/$skill is installed but not enabled in $sources"
      status=1
    fi
  done
done

count="$(echo "$enabled" | wc -l | tr -d ' ')"
if [ "$status" -eq 0 ] && [ "$1" = "--removed" ]; then
  echo "all $count enabled skills are removed"
elif [ "$status" -eq 0 ]; then
  echo "skills match $sources: $count enabled"
fi
exit "$status"
