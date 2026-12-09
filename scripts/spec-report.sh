#!/usr/bin/env bash
# Writes and reads the run report of a spec: specs/reports/<NN-slug>.md.
# One call per action, so /spec-run and its agents spend no tokens re-emitting report text.
#
# Usage:
#   scripts/spec-report.sh init  <NN>                              create the file if missing; prints its path
#   scripts/spec-report.sh state <NN> "<run state>"                update the Run state and Updated header lines
#   scripts/spec-report.sh event <NN> "<event>" "<detail>" ["<run state>"]
#                                                                  append an orchestrator event; optional new run state
#   scripts/spec-report.sh append <NN> < report.md                 append an agent report (stdin) verbatim;
#                                                                  adds the date to its first "## " heading
#   scripts/spec-report.sh last  <NN> Implementer|Verifier ["<subsection>"]
#                                                                  print the last report of that agent, or only one
#                                                                  "### <subsection>" of it (e.g. "Deviations (blocking)")
#   scripts/spec-report.sh usage <NN> "<agent and round>" <model> <tokens> <tool uses> <seconds> ["<run state>"]
#                                                                  append a usage event (from the agent's completion
#                                                                  notification; "-" when unknown); optional new run state
#   scripts/spec-report.sh usage-total <NN>                        sum the usage events of the report, per model and total
set -euo pipefail

cd "$(git rev-parse --show-toplevel)"

usage() { sed -n '5,19p' "$0" | sed 's/^# \{0,1\}//' >&2; exit 2; }

cmd="${1:-}"; nn="${2:-}"
[ -n "$cmd" ] && [ -n "$nn" ] || usage

# Accept NN or NN-slug.
spec=$(ls specs/"$nn".md specs/"${nn%%-*}"-*.md 2>/dev/null | head -n 1 || true)
[ -n "$spec" ] || { echo "Spec not found: specs/$nn-*.md" >&2; exit 1; }
slug=$(basename "$spec" .md)
report="specs/reports/$slug.md"
today=$(date +%F)

ensure() {
  [ -f "$report" ] && return
  mkdir -p specs/reports
  title=$(grep -m1 -E '^# ' "$spec" | sed -E 's/^# *(SPEC [0-9]+ *[—-] *)?//')
  printf '# Reports — SPEC %s: %s\n\n> **Run state:** -\n> **Updated:** %s\n' "${slug%%-*}" "$title" "$today" > "$report"
}

set_state() {
  ensure
  if grep -q -E '^> \*\*Run state:\*\*' "$report"; then
    # Replace both header lines in place; '|' as sed delimiter, escape it in the value.
    v=$(printf '%s' "$1" | sed 's/[|&\\]/\\&/g')
    sed -i -E "s|^> \*\*Run state:\*\*.*|> **Run state:** $v|; s|^> \*\*Updated:\*\*.*|> **Updated:** $today|" "$report"
  else
    # Older file without a header: insert it under the title.
    sed -i "1a\\
\\
> **Run state:** $1\\
> **Updated:** $today" "$report"
  fi
}

case "$cmd" in
  init)
    ensure
    echo "$report"
    ;;
  state)
    [ -n "${3:-}" ] || usage
    set_state "$3"
    ;;
  event)
    [ -n "${3:-}" ] && [ -n "${4:-}" ] || usage
    ensure
    printf '\n## Orchestrator — %s — %s\n- Detail: %s\n' "$today" "$3" "$4" >> "$report"
    [ -n "${5:-}" ] && set_state "$5"
    ;;
  append)
    ensure
    body=$(cat)
    [ -n "$body" ] || { echo "Empty report on stdin." >&2; exit 1; }
    printf '\n%s\n' "$body" | awk -v d="$today" '!done && /^## / { if ($0 !~ d) $0 = $0 " — " d; done=1 } { print }' >> "$report"
    ;;
  last)
    agent="${3:-}"; sub="${4:-}"
    [[ "$agent" =~ ^(Implementer|Verifier)$ ]] || usage
    [ -f "$report" ] || { echo "No report file: $report" >&2; exit 1; }
    section=$(awk -v a="## $agent" '
      index($0, a) == 1 { buf = ""; keep = 1 }
      /^## / && index($0, a) != 1 { keep = 0 }
      keep { buf = buf $0 "\n" }
      END { printf "%s", buf }' "$report")
    [ -n "$section" ] || { echo "No $agent report in $report" >&2; exit 1; }
    if [ -z "$sub" ]; then
      printf '%s' "$section"
    else
      printf '%s' "$section" | awk -v s="### $sub" '
        index($0, s) == 1 { keep = 1; next }
        /^### / { keep = 0 }
        keep { print }'
    fi
    ;;
  usage)
    [ -n "${3:-}" ] && [ -n "${4:-}" ] && [ -n "${5:-}" ] && [ -n "${6:-}" ] && [ -n "${7:-}" ] || usage
    ensure
    printf '\n## Orchestrator — %s — usage\n- Detail: %s — model %s — %s tokens — %s tool uses — %s s\n' \
      "$today" "$3" "$4" "$5" "$6" "$7" >> "$report"
    [ -n "${8:-}" ] && set_state "$8"
    ;;
  usage-total)
    [ -f "$report" ] || { echo "No report file: $report" >&2; exit 1; }
    awk '
      /^## Orchestrator — .* — usage$/ { getline; n = split($0, p, " — ")
        model = p[n-3]; sub(/^model /, "", model)
        tok = p[n-2]; sub(/ tokens$/, "", tok)
        tools = p[n-1]; sub(/ tool uses$/, "", tools)
        secs = p[n]; sub(/ s$/, "", secs)
        runs[model]++; t[model] += tok; u[model] += tools; d[model] += secs
        T += tok; U += tools; D += secs; R++ }
      END {
        if (!R) { print "No usage events."; exit }
        for (m in runs) printf "%-8s %2d runs  %9d tokens  %4d tool uses  %6d s\n", m, runs[m], t[m], u[m], d[m]
        printf "%-8s %2d runs  %9d tokens  %4d tool uses  %6d s\n", "total", R, T, U, D }' "$report"
    ;;
  *) usage ;;
esac
