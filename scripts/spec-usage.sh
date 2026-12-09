#!/usr/bin/env bash
# Token usage history of the spec workflow, one row per spec, read from specs/reports/*.md.
#
# How to use:
#   scripts/spec-usage.sh            table of every spec with recorded usage, plus a total row
#   scripts/spec-usage.sh 14         detail of one spec: each agent run (round, model, tokens, tools, time)
#
# Columns: agent runs, verifier rounds, tokens per model, total tokens, tool uses, minutes.
# Source: the "usage" events that /spec-run writes when each agent finishes
# (scripts/spec-report.sh usage). Committed reports are the history; git log shows when.
# Not included: the /spec-run orchestrator itself, /spec-audit and /spec-plan sessions.
# For those, use /cost inside a session, or `npx ccusage` for all Claude Code sessions.
set -euo pipefail

cd "$(git rev-parse --show-toplevel)"

if [ -n "${1:-}" ]; then
  report=$(ls specs/reports/"${1%%-*}"-*.md 2>/dev/null | head -n 1 || true)
  [ -n "$report" ] || { echo "No report for SPEC $1" >&2; exit 1; }
  echo "$(basename "$report" .md)"
  awk '/^## Orchestrator — .* — usage$/ { d = $4; getline; sub(/^- Detail: /, ""); print d " — " $0 }' "$report" |
    grep . || echo "No usage events (run before usage tracking, or interrupted)."
  echo
  scripts/spec-report.sh usage-total "$1"
  exit 0
fi

shopt -s nullglob
files=(specs/reports/[0-9]*.md)
[ ${#files[@]} -gt 0 ] || { echo "No reports in specs/reports/."; exit 0; }

awk '
  FNR == 1 { spec = FILENAME; sub(/^.*\//, "", spec); sub(/\.md$/, "", spec); n = substr(spec, 1, 2) }
  /^## Orchestrator — .* — usage$/ {
    getline
    k = split($0, p, " — ")
    who = p[1]; sub(/^- Detail: /, "", who)
    model = p[k-3]; sub(/^model /, "", model)
    tok = p[k-2]; sub(/ tokens$/, "", tok)
    tools = p[k-1]; sub(/ tool uses$/, "", tools)
    secs = p[k]; sub(/ s$/, "", secs)
    seen[n] = 1; runs[n]++
    if (who ~ /^Verifier/) vr[n]++
    if (model == "opus") op[n] += tok; else if (model == "sonnet") so[n] += tok; else ot[n] += tok
    t[n] += tok; u[n] += tools; s[n] += secs
  }
  END {
    for (x in seen) order[++m] = x
    if (!m) { print "No usage events yet. /spec-run records them from now on."; exit }
    fmt = "%-5s %5s %6s %12s %12s %10s %12s %6s %6s\n"
    printf fmt, "SPEC", "RUNS", "VERIF", "SONNET", "OPUS", "OTHER", "TOTAL", "TOOLS", "MIN"
    # simple sort by spec number
    for (i = 1; i <= m; i++) for (j = i + 1; j <= m; j++) if (order[j] < order[i]) { tmp = order[i]; order[i] = order[j]; order[j] = tmp }
    for (i = 1; i <= m; i++) {
      x = order[i]
      printf fmt, x, runs[x], vr[x] + 0, so[x] + 0, op[x] + 0, ot[x] + 0, t[x], u[x], int(s[x] / 60 + 0.5)
      R += runs[x]; V += vr[x]; S += so[x]; O += op[x]; X += ot[x]; T += t[x]; U += u[x]; Z += s[x]
    }
    printf fmt, "total", R, V, S, O, X, T, U, int(Z / 60 + 0.5)
    printf "\naverage per spec: %d tokens\n", T / m
  }' "${files[@]}"
