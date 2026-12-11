#!/usr/bin/env bash
# Mechanical pre-check of a spec against the current code.
# Lists dependency status, files the spec names that changed since the spec's date,
# and names the spec references that do not exist in the code. A missing name declared in
# '## Nombres nuevos' of the spec or of a dependency (transitively) is expected; any other
# missing name is a finding: stale, or a new name the spec forgot to declare.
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

# Where real names live: every tracked file except specs, roadmap, docs and module docs,
# which would match the spec's own wording.
search_paths=(. ':(exclude)specs' ':(exclude)ROADMAP.md' ':(exclude)docs' ':(exclude,glob)modules/*/MODULE.md')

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

# Normalize backtick tokens (stdin) into searchable names.
normalize() {
  grep -oE '`[^`]+`' | tr -d '`' | sed -E \
  -e 's/^\\d //' \
  -e 's/\(\)$//' \
  -e 's/<[^>]*>$//' \
  -e 's#/\*$##' \
  -e 's/\[\]$//' \
  -e 's/\.$//' |
  grep -vE ' |^\[|^[0-9]+$|^[0-9a-f]{8}-[0-9a-f-]+$' |
  # Plain lowercase words (field names, verbs) are too generic to check.
  grep -vE '^[a-z]+$' |
  # Code fragments, routes, globs, config values, numbers: not names that a file or type defines.
  grep -vE '[(){}"*$^=,:]|^[./-]|/$|^[0-9.]+$' |
  # Framework namespaces never live in this repository.
  grep -vE '^(Microsoft|System)\.' |
  awk 'length($0) >= 3' | sort -u
}

tokens=$(normalize < "$spec")

# Names declared in '## Nombres nuevos' of this spec and of every spec it depends on (transitively).
# A missing name that one of them declares is expected; any other missing name is stale or undeclared.
new_names_section() {
  awk '/^## /{p = ($0 ~ /^## (Nombres nuevos|New names)[[:space:]]*$/); next} p' "$1"
}
declared=""
has_section=false
queue=("$spec")
seen=" "
while [ ${#queue[@]} -gt 0 ]; do
  f="${queue[0]}"; queue=("${queue[@]:1}")
  case "$seen" in *" $f "*) continue ;; esac
  seen="$seen$f "
  section_text=$(new_names_section "$f")
  if [ -n "$section_text" ]; then
    [ "$f" = "$spec" ] && has_section=true
    declared+=$'\n'"$(echo "$section_text" | normalize || true)"
  fi
  for n in $(grep -m1 -E '^> \*\*Depends on:\*\*' "$f" | grep -oE 'SPEC [0-9]+' | awk '{print $2}' || true); do
    d=$(ls specs/"$n"-*.md 2>/dev/null | head -n 1 || true)
    [ -n "$d" ] && queue+=("$d")
  done
done
declared=$(echo "$declared" | sed '/^$/d' | sort -u)

# Declared: exact name; a path that is part of a declared path (its folder, or a shorter suffix);
# or a qualified name (app.MapHealth) whose last segment is declared.
is_declared() {
  local t="$1"
  [ -n "$declared" ] || return 1
  echo "$declared" | grep -qxF -- "$t" && return 0
  if [[ "$t" == */* || "$t" =~ \.(cs|csproj|sql|md|json|ya?ml|props|slnx|sln|sh|py|xml|editorconfig)$ ]]; then
    echo "$declared" | grep '/' | grep -qF -- "$t" && return 0
  fi
  [[ "$t" == *.* ]] && echo "$declared" | grep -qxF -- "${t##*.}" && return 0
  return 1
}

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
echo "## Names not found in code"
missing=0
expected=0
found=0
undeclared=""
while IFS= read -r t; do
  [ -z "$t" ] && continue
  if [[ "$t" == */* || "$t" =~ \.(cs|csproj|sql|md|json|ya?ml|props|slnx|sln|sh|py|xml|editorconfig)$ ]]; then
    # Path-like: match against tracked file paths.
    if git ls-files | grep -v '^specs/' | grep -qF -- "$t"; then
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
  if is_declared "$t"; then
    expected=$((expected + 1)); continue
  fi
  undeclared+="- $t"$'\n'
  missing=$((missing + 1))
done <<< "$tokens"
$has_section || echo "- warning: the spec has no '## Nombres nuevos' section; every missing name is listed as undeclared"
echo "- declared as new (this spec or its dependencies): $expected"
echo "- not declared (stale, or a new name missing from '## Nombres nuevos'): $missing"
printf '%s' "$undeclared"

echo
echo "## Declared as new but already in code"
already=0
while IFS= read -r t; do
  [ -z "$t" ] && continue
  if [[ "$t" == */* || "$t" =~ \.(cs|csproj|sql|md|json|ya?ml|props|slnx|sln|sh|py|xml|editorconfig)$ ]]; then
    git ls-files | grep -v '^specs/' | grep -qE -- "(^|/)$(printf '%s' "$t" | sed 's/[.[\*^$]/\\&/g')\$" || continue
  else
    git grep -qwF -- "$t" -- "${search_paths[@]}" 2>/dev/null || continue
  fi
  echo "- $t"
  already=$((already + 1))
done <<< "$(new_names_section "$spec" | grep -viE '^- *Extern' | normalize || true)"
[ "$already" -eq 0 ] && echo "- none (normal before implementation; on a resumed run, expected)"

echo
echo "Summary: $found names found, $expected declared new, $missing not declared."
