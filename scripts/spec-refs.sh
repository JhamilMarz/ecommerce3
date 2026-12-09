#!/usr/bin/env bash
# Mechanical pre-check of a spec against the current code.
# Lists dependency status, files the spec names that changed since the spec's date,
# and names the spec references that do not exist in the code (new in the spec, or stale).
# Usage: scripts/spec-refs.sh <NN | NN-slug>
set -euo pipefail

cd "$(git rev-parse --show-toplevel)"

arg="${1:-}"
if [ -z "$arg" ]; then
  echo "Usage: scripts/spec-refs.sh <NN | NN-slug>" >&2
  exit 2
fi

spec=$(ls specs/"${arg}"*.md 2>/dev/null | head -n 1 || true)
if [ -z "$spec" ]; then
  spec=$(ls specs/*-"${arg}".md 2>/dev/null | head -n 1 || true)
fi
if [ -z "$spec" ]; then
  echo "Spec not found: $arg" >&2
  exit 1
fi

# Where real names live: every tracked file except specs, roadmap, ADRs and frozen manual tests,
# which would match the spec's own wording.
search_paths=(. ':(exclude)specs' ':(exclude)ROADMAP.md' ':(exclude)docs/adr' ':(exclude)Notes/ManualTesting')

header_value() {
  grep -m1 -E "^> \*\*$1:\*\*" "$spec" | sed -E "s/^> \*\*$1:\*\* *//" || true
}

status=$(header_value "Status")
# A previous /spec-audit resets the baseline: compare against the audit date when present.
date=$(header_value "Audited")
[ -z "$date" ] && date=$(header_value "Date")
depends=$(header_value "Depends on")

echo "SPEC: $spec"
echo "Status: ${status:-<missing>}"
echo "Baseline date (Audited, else Date): ${date:-<missing>}"

echo
echo "## Dependencies"
deps=$(echo "$depends" | grep -oE "SPEC [0-9]+" | awk '{print $2}' || true)
if [ -z "$deps" ]; then
  echo "- none"
else
  for n in $deps; do
    dep_file=$(ls specs/"$n"-*.md 2>/dev/null | head -n 1 || true)
    if [ -z "$dep_file" ]; then
      echo "- SPEC $n: FILE NOT FOUND"
    else
      dep_status=$(grep -m1 -E "^> \*\*Status:\*\*" "$dep_file" | sed -E 's/^> \*\*Status:\*\* *//')
      echo "- SPEC $n: $dep_status"
    fi
  done
fi

# Extract backtick tokens and normalize them into searchable names.
tokens=$(grep -oE '`[^`]+`' "$spec" | tr -d '`' | sed -E \
  -e 's/^\\d //' \
  -e 's/\(\)$//' \
  -e 's/<[^>]*>$//' \
  -e 's#/\*$##' \
  -e 's/\[\]$//' |
  grep -vE ' |^\[|^[0-9]+$|^[0-9a-f]{8}-[0-9a-f-]+$' |
  # Plain lowercase words (field names, verbs) are too generic to check.
  grep -vE '^[a-z]+$' |
  awk 'length($0) >= 3' | sort -u)

echo
echo "## Files named by the spec that changed since ${date:-<no date>}"
if [ -z "$date" ]; then
  echo "- skipped: spec has no Date"
else
  changed=$(git log --since="$date" --name-only --pretty=format: -- "${search_paths[@]}" | sed '/^$/d' | sort -u)
  commits=$(git log --since="$date" --oneline | wc -l | tr -d ' ')
  echo "- commits since date: $commits"
  hits=0
  while IFS= read -r f; do
    [ -z "$f" ] && continue
    base=$(basename "$f")
    stem="${base%.*}"
    if echo "$tokens" | grep -qxF -e "$base" -e "$stem" -e "$f"; then
      echo "- $f"
      hits=$((hits + 1))
    fi
  done <<< "$changed"
  [ "$hits" -eq 0 ] && echo "- none"
fi

echo
echo "## Names not found in code (new in this spec, or stale)"
missing=0
found=0
while IFS= read -r t; do
  [ -z "$t" ] && continue
  if [[ "$t" == */* || "$t" =~ \.(cs|sql|md|json|yml|csproj|sln)$ ]]; then
    # Path-like: match against tracked file paths.
    if git ls-files -- "${search_paths[@]}" | grep -qF -- "$t"; then
      found=$((found + 1)); continue
    fi
  else
    if git grep -qF -- "$t" -- "${search_paths[@]}" 2>/dev/null; then
      found=$((found + 1)); continue
    fi
    # Qualified names (Identity.UserNotFound, iam.users): retry with the last segment.
    last="${t##*.}"
    if [[ "$t" == *.* && ${#last} -ge 4 ]] && git grep -qwF -- "$last" -- "${search_paths[@]}" 2>/dev/null; then
      found=$((found + 1)); continue
    fi
  fi
  echo "- $t"
  missing=$((missing + 1))
done <<< "$tokens"
[ "$missing" -eq 0 ] && echo "- none"

echo
echo "Summary: $found names found, $missing not found."
