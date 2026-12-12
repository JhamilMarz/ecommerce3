#!/usr/bin/env bash
# Static shape check of one or more specs: does each spec meet the "small and deterministic"
# rules before anyone implements it? It reads only the spec file, never the code
# (scripts/spec-refs.sh compares a spec with the code).
#
# How to use:
#   scripts/spec-lint.sh 06            one spec
#   scripts/spec-lint.sh 06 07 08      several specs (a /spec-plan group)
#   scripts/spec-lint.sh 06-09         a range
#
# Criterion tags: [test] <location>, [cmd] `<shell command, exit 0 = pass>`, [manual: reason], [n/a: reason].
#
# Output: only the checks that are not OK, then one Result line per spec.
# Exit code: 0 if no spec has a FAIL (WARN allowed), 1 if any FAIL, 2 on usage error.
#
# Limits are the definition of a small spec in .claude/skills/spec-plan/SKILL.md.
set -euo pipefail

cd "$(git rev-parse --show-toplevel)"

STEPS_MIN=3
STEPS_MAX=5
FILES_WARN=25
FILES_FAIL=35
# Words that leave a choice to the implementer. Checked in the plan, outside backticks and code blocks.
VAGUE_CASE='TBD|TODO|FIXME'
VAGUE='por definir|a definir|a elegir|o similar|etc\.|según convenga|si hace falta|si es necesario|\?|¿'
# Words that leave a version or a tool choice to the implementer (CLAUDE.md, hard rule 20).
UNPINNED='última estable|última versión|más reciente|versión actual|al implementar|latest|newest|most recent'

resolve() {
  local arg="$1" f
  f=$(ls specs/"${arg}"*.md 2>/dev/null | head -n 1 || true)
  [ -z "$f" ] && f=$(ls specs/*-"${arg}".md 2>/dev/null | head -n 1 || true)
  echo "$f"
}

# Lines of one "## " section. $2 is an ERE alternation of accepted headings.
section() {
  awk -v h="^## (${2})[[:space:]]*$" '/^## /{p = ($0 ~ h); next} p' "$1"
}

# Text without fenced code blocks and without backtick spans.
prose() {
  awk '/^```/{c = !c; print ""; next} { print (c ? "" : $0) }' | sed -E 's/`[^`]*`/X/g'
}

lint_one() {
  local spec="$1" fails=0 warns=0
  echo "SPEC: $spec"
  fail() { echo "FAIL  $*"; fails=$((fails + 1)); }
  warn() { echo "WARN  $*"; warns=$((warns + 1)); }

  # Header labels (English, parsed by the scripts).
  local label
  for label in Status "Depends on" Date Objective ADR Context; do
    grep -qE "^> \*\*${label}:\*\* *[^ ]" "$spec" || fail "header: missing '> **${label}:**'"
  done
  grep -qE '^> \*\*Part of:\*\*' "$spec" || warn "header: missing '> **Part of:**' (required in /spec-plan groups)"

  # Objective: one sentence.
  local objective sentences
  objective=$(grep -m1 -E '^> \*\*Objective:\*\*' "$spec" | sed -E 's/^> \*\*Objective:\*\* *//' || true)
  if [ -n "$objective" ]; then
    sentences=$(echo "$objective" | sed -E 's/`[^`]*`/X/g' | grep -oE '[.!?]( |$)' | wc -l | tr -d ' ')
    [ "$sentences" -gt 1 ] && fail "objective: $sentences sentences (max 1); split the spec"
  fi

  # Required sections.
  local plan criteria
  plan=$(section "$spec" 'Plan de implementación|Implementation plan')
  criteria=$(section "$spec" 'Criterios de aceptación|Acceptance criteria')
  [ -z "$plan" ] && fail "section: missing '## Plan de implementación'"
  [ -z "$criteria" ] && fail "section: missing '## Criterios de aceptación'"
  [ -z "$(section "$spec" 'Decisiones|Decisions')" ] && fail "section: missing '## Decisiones'"
  [ -z "$(section "$spec" 'Nombres nuevos|New names' | grep -E '`[^`]+`|[Nn]inguno|[Nn]one')" ] &&
    fail "section: missing or empty '## Nombres nuevos' (list in backticks, or 'ninguno')"
  local toolchain
  toolchain=$(section "$spec" 'Verificación de herramientas|Toolchain verification')
  if [ -z "$(echo "$toolchain" | grep -E '^\|.*\|.*\||[Nn]inguno|[Nn]one|[Vv]er SPEC|[Ss]ee SPEC')" ]; then
    fail "section: missing or empty '## Verificación de herramientas' (table of executed facts, 'ver SPEC NN', or 'ninguno' with reason)"
  fi
  local unpinned
  unpinned=$(prose < "$spec" | grep -noiE "(^|[^[:alnum:]_])(${UNPINNED})([^[:alnum:]_]|$)" | head -n 5 | tr '\n' ' ' || true)
  [ -n "$unpinned" ] && fail "unpinned: a version or tool choice is left to the implementer (line:word) $unpinned; pin the value verified in the probe"

  # Plan: step count, every step names something concrete, no vague words.
  local steps=0
  if [ -n "$plan" ]; then
    steps=$(echo "$plan" | grep -cE '^[0-9]+\. ' || true)
    if [ "$steps" -lt "$STEPS_MIN" ] || [ "$steps" -gt "$STEPS_MAX" ]; then
      fail "plan: $steps steps (allowed $STEPS_MIN-$STEPS_MAX)"
    fi
    local bare s
    bare=$(echo "$plan" | awk '
      /^[0-9]+\. /{ if (n) check(); n = $1; text = $0; next }
      n { text = text "\n" $0 }
      END { if (n) check() }
      function check() { if (text !~ /`[^`]+`/) print n }
    ')
    for s in $bare; do fail "plan: step $s names no file, type or code in backticks"; done
    local vague
    vague=$( { echo "$plan" | prose | grep -noE "$VAGUE_CASE"; echo "$plan" | prose | grep -noiE "$VAGUE"; } |
      head -n 5 | tr '\n' ' ' || true)
    [ -n "$vague" ] && fail "plan: vague wording leaves a choice to the implementer (line:word) $vague"
  fi

  # Acceptance criteria: risk class, verification tag, tests for critical and high.
  local ncrit=0 nmanual=0
  if [ -n "$criteria" ]; then
    local line text n=0
    while IFS= read -r line; do
      n=$((n + 1))
      text="${line%% — \[*}"
      echo "$line" | grep -qE '\[(crítico|alto|normal)\]' ||
        fail "criterion $n: no risk class [crítico|alto|normal]"
      echo "$line" | grep -qE '\[test\]|\[cmd\] `[^`]+`|\[manual: [^]]+\]|\[n/a: [^]]+\]' ||
        fail "criterion $n: no tag [test] <location>, [cmd] \`<command>\`, [manual: reason] or [n/a: reason]"
      if echo "$line" | grep -qE '\[(crítico|alto)\]' && ! echo "$line" | grep -qE '\[test\]|\[cmd\] `[^`]+`'; then
        fail "criterion $n: [crítico]/[alto] needs [test] or [cmd] \`<command>\`"
      fi
      echo "$line" | grep -qE '\[manual: [^]]+\]' && nmanual=$((nmanual + 1))
    done < <(echo "$criteria" | grep -E '^- \[[ xX]\] ')
    ncrit=$n
    [ "$nmanual" -gt 0 ] && warn "criteria: $nmanual [manual] items; the pipeline cannot check them (use [cmd] \`...\` when a command proves it)"
    [ "$ncrit" -eq 0 ] && fail "criteria: no '- [ ]' items"
    local texts
    texts=$(echo "$criteria" | grep -E '^- \[[ xX]\] ' | sed -E 's/ — \[.*$//')
    echo "$texts" | grep -qiE 'build' || fail "criteria: no build criterion"
    echo "$texts" | grep -qiE 'dotnet test|suite|(^|[^[:alnum:]])tests?([^[:alnum:]]|$)' ||
      fail "criteria: no full test-suite criterion"
    echo "$texts" | grep -qE 'verify-rules' || fail "criteria: no scripts/verify-rules.sh criterion"
  fi

  # Size: distinct file paths named anywhere in the spec.
  local files
  files=$(grep -oE '`[^` ]+`' "$spec" | tr -d '`' |
    grep -E '/|\.(cs|csproj|sql|md|json|ya?ml|props|slnx|sh|py|xml|env|example|editorconfig)$' |
    grep -vE '^/(api|health)|^https?:' | sort -u | wc -l | tr -d ' ')
  if [ "$files" -gt "$FILES_FAIL" ]; then
    fail "size: $files distinct paths (max $FILES_FAIL); split the spec"
  elif [ "$files" -gt "$FILES_WARN" ]; then
    warn "size: $files distinct paths (guideline $FILES_WARN)"
  fi

  local result=OK
  [ "$warns" -gt 0 ] && result=WARN
  [ "$fails" -gt 0 ] && result=FAIL
  echo "Result: $result ($fails FAIL, $warns WARN) — steps=$steps paths=$files criteria=$ncrit"
  [ "$fails" -eq 0 ]
}

[ $# -gt 0 ] || { echo "Usage: scripts/spec-lint.sh <NN | NN-slug | NN-MM> [...]" >&2; exit 2; }

args=()
for a in "$@"; do
  if [[ "$a" =~ ^([0-9]+)-([0-9]+)$ ]] && [ -z "$(resolve "$a")" ]; then
    for ((i = 10#${BASH_REMATCH[1]}; i <= 10#${BASH_REMATCH[2]}; i++)); do args+=("$(printf '%02d' "$i")"); done
  else
    args+=("$a")
  fi
done

status=0
first=true
for a in "${args[@]}"; do
  spec=$(resolve "$a")
  if [ -z "$spec" ]; then
    echo "Spec not found: $a" >&2
    status=1
    continue
  fi
  $first || echo
  first=false
  lint_one "$spec" || status=1
done
exit $status
