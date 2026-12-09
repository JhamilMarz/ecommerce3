#!/usr/bin/env bash
# Status view of all specs, built from the files (single source of truth):
# spec header (Status, Depends on), report header (Run state), git branches and, optionally, pull requests.
# Usage: scripts/spec-status.sh [--all] [--pr]
#   --all  include Implementado and Obsoleto specs (hidden by default)
#   --pr   query GitHub for pull request state (needs gh, network)
set -euo pipefail

cd "$(git rev-parse --show-toplevel)"

show_all=false
with_pr=false
for a in "$@"; do
  case "$a" in
    --all) show_all=true ;;
    --pr) with_pr=true ;;
    *) echo "Usage: scripts/spec-status.sh [--all] [--pr]" >&2; exit 2 ;;
  esac
done

field() { # field <file> <label>
  grep -m1 -E "^> \*\*$2:\*\*" "$1" 2>/dev/null | sed -E "s/^> \*\*$2:\*\* *//" || true
}

is_done() { [[ "$1" =~ ^(Implementado|Implemented)$ ]]; }
is_hidden() { [[ "$1" =~ ^(Implementado|Implemented|Obsoleto|Obsolete)$ ]]; }
is_approved() { [[ "$1" =~ ^(Aprobado|Approved)$ ]]; }

declare -A status_of
for f in specs/[0-9]*.md; do
  n=$(basename "$f" | cut -d- -f1)
  status_of[$n]=$(field "$f" "Status")
done

declare -A pr_of
if $with_pr; then
  if command -v gh >/dev/null 2>&1; then
    while IFS=$'\t' read -r branch info; do
      pr_of[$branch]="$info"
    done < <(gh pr list --state all --limit 200 --json headRefName,number,state \
      --jq '.[] | "\(.headRefName)\t#\(.number) \(.state | ascii_downcase)"' 2>/dev/null || true)
  else
    echo "(gh not installed: PR column skipped)" >&2
  fi
fi

branches=$(git branch --format='%(refname:short)')
current=$(git branch --show-current)

rows="SPEC|TITLE|STATUS|DEPS|RUN STATE|BRANCH|PR"
next=""
attention=""

for f in specs/[0-9]*.md; do
  slug=$(basename "$f" .md)
  n=${slug%%-*}
  status=${status_of[$n]:-?}
  if is_hidden "$status" && ! $show_all; then continue; fi

  # Dependencies: "ok" when all are Implemented, else the pending numbers.
  pending=""
  for d in $(field "$f" "Depends on" | grep -oE "SPEC [0-9]+" | awk '{print $2}'); do
    is_done "${status_of[$d]:-}" || pending="$pending $d"
  done
  deps=${pending:+waits${pending}}
  deps=${deps:-ok}

  # Title from "# SPEC NN — <title>", shortened to keep the table readable.
  title=$(grep -m1 -E '^# ' "$f" | sed -E 's/^# *(SPEC [0-9]+ *[—-] *)?//')
  [ ${#title} -gt 45 ] && title="${title:0:44}…"

  report="specs/reports/$slug.md"
  run=$(field "$report" "Run state")
  run=${run:--}

  branch="spec-$slug"
  if echo "$branches" | grep -qxF "$branch"; then
    b="yes"; [ "$branch" = "$current" ] && b="yes (current)"
  else
    b="-"
  fi

  pr=${pr_of[$branch]:--}
  rows="$rows
$n|$title|$status|$deps|$run|$b|$pr"

  if is_approved "$status" && [ "$deps" = "ok" ] && [ "$run" = "-" ]; then
    next="$next $n"
  fi
  if [[ "$run" =~ ^(blocked|rejected|running|approved|commit\ declined) ]]; then
    attention="$attention
- SPEC $n: $run"
  fi
done

echo "$rows" | column -t -s '|'

echo
echo "Ready to run (Approved, dependencies done, never run):${next:- none}"
if [ -n "$attention" ]; then
  echo "Needs your attention:$attention"
  echo "(\"running\" with no open /spec-run session means the run was interrupted: re-run /spec-run NN.)"
fi
