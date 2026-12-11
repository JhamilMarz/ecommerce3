#!/usr/bin/env bash
# Ships one spec after /spec-run approved it: commit, push, pull request, wait for CI, merge.
# Mechanical steps only, so no LLM tokens are spent on them.
#
# How to use:
#   1. /spec-run NN ends with "approved — awaiting ship" and the spec marked Implementado.
#   2. On branch spec-NN-slug, run:   scripts/spec-ship-auto.sh NN (o --retry)
#   3. The script shows the files it will commit and asks for confirmation, then commits,
#      pushes, opens the PR (or reuses the open one), waits for CI and squash-merges if CI passes.
#      After the merge you are on an updated main and the spec branch is deleted.
#   4. If CI fails, the PR stays open and the script prints the failing log. Fix it on the branch
#      (yourself, or by asking Claude with the log), commit, and run the same command again:
#      it pushes to the open PR and waits for CI again.
#
# Options:
#   --no-merge     stop after the PR is open (you review and merge by hand on GitHub)
#   --retry        if CI fails, re-run the failed jobs once before giving up (flaky tests, Docker pulls)
#   --yes          do not ask before committing (non-interactive use)
#   --type <t>     commit type: feat (default), fix, test, docs, refactor, chore
#   --quiet        on CI failure, write the failing log to .pipeline/ci-<NN>.log instead of the terminal
#                  (used by scripts/spec_pipeline_serie.py)
#
# Exit codes: 0 merged (or nothing to wait for), 10 PR left open (--no-merge), 20 CI failed (PR open),
#             1 any other error.
#
# Why the script waits instead of GitHub native auto-merge: the repository is public on GitHub Free,
# so branch protection and native auto-merge are available, but they need repository settings
# (allow auto-merge, required check `ci`). Waiting here works with or without those settings and
# gives the pipeline a result to act on. Keep the terminal open while CI runs; Ctrl+C is safe:
# re-run the command later. Without any workflow in .github/workflows (before SPEC 05) there is
# no CI to wait for: the script merges right away and says so.
#
# Requires: gh authenticated (gh auth login), Docker not needed locally (CI runs the tests).
set -euo pipefail

cd "$(git rev-parse --show-toplevel)"

die() { echo "ERROR: $*" >&2; exit 1; }

nn=""; merge=true; retry=false; yes=false; quiet=false; type="feat"
while [ $# -gt 0 ]; do
  case "$1" in
    --no-merge) merge=false ;;
    --retry) retry=true ;;
    --yes) yes=true ;;
    --quiet) quiet=true ;;
    --type) shift; type="${1:-}" ;;
    -h|--help) sed -n '2,33p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) [ -z "$nn" ] && nn="$1" || die "unexpected argument: $1" ;;
  esac
  shift
done
[ -n "$nn" ] || die "usage: scripts/spec-ship-auto.sh <NN> [--no-merge] [--retry] [--yes] [--quiet] [--type feat|fix|...]"
[[ "$type" =~ ^(feat|fix|test|docs|refactor|chore)$ ]] || die "invalid --type: $type"
command -v gh >/dev/null 2>&1 || die "GitHub CLI (gh) is not installed"

spec=$(ls specs/"${nn%%-*}"-*.md 2>/dev/null | head -n 1 || true)
[ -n "$spec" ] || die "spec not found: specs/$nn-*.md"
slug=$(basename "$spec" .md)
n=${slug%%-*}
branch="spec-$slug"

# 1. Guards.
[ "$(git branch --show-current)" = "$branch" ] || die "current branch is '$(git branch --show-current)', expected '$branch'"
status=$(grep -m1 -E '^> \*\*Status:\*\*' "$spec" | sed -E 's/^> \*\*Status:\*\* *//')
[[ "$status" =~ ^(Implementado|Implemented)$ ]] || die "spec status is '$status'; /spec-run must approve it first"

# 2. Commit pending changes (first run). A re-run after a CI fix commits the fix too.
if [ -n "$(git status --porcelain)" ]; then
  echo "Files to commit on $branch:"
  git status --short
  if ! $yes; then
    read -r -p "Commit all of them? [y/N] " answer
    [[ "$answer" =~ ^[yY]$ ]] || die "aborted; stage and commit by hand, then re-run"
  fi

  if git log --oneline main..HEAD | grep -q .; then
    # Already committed once: this is a fix after CI or review.
    subject="fix: CI corrections for SPEC $n"
    git add -A
    git commit -q -m "$subject" -m ""
  else
    title=$(grep -m1 -E '^# ' "$spec" | sed -E 's/^# *(SPEC [0-9]+ *[—-] *)?//')
    objective=$(grep -m1 -E '^> \*\*Objective:\*\*' "$spec" | sed -E 's/^> \*\*Objective:\*\* *//' || true)
    modules=$( { git diff --name-only main; git ls-files --others --exclude-standard; } |
      grep -oE '^(modules/[^/]+|platform)/' |
      sed -E 's#^modules/##; s#/$##' | sort -u)
    scope=""
    [ "$(echo "$modules" | grep -c .)" -eq 1 ] && scope="($(echo "$modules" | tr '[:upper:]' '[:lower:]'))"
    subject="$type$scope: $title (SPEC $n)"
    # Report state first, so the committed report shows it.
    scripts/spec-report.sh event "$n" "commit" "$subject (scripts/spec-ship-auto.sh)" "committed" >/dev/null
    git add -A
    msg=(-m "$subject")
    [ -n "$objective" ] && msg+=(-m "$objective")
    git commit -q "${msg[@]}" -m ""
  fi
  echo "Committed: $(git log -1 --pretty='%h %s')"
fi
git log --oneline main..HEAD | grep -q . || die "no commits on $branch ahead of main"

# 3. Push and open the PR, or reuse the open one.
pr=$(gh pr view "$branch" --json number,state -q 'select(.state=="OPEN") | .number' 2>/dev/null || true)
if [ -n "$pr" ]; then
  git push -q
  echo "Pushed to open PR #$pr"
else
  scripts/spec-pr.sh "$n" ""
  pr=$(gh pr view "$branch" --json number -q .number)
fi
echo "PR: $(gh pr view "$pr" --json url -q .url)"

$merge || { echo "--no-merge: review and merge the PR on GitHub."; exit 10; }

# 4. Wait for CI. Checks take a few seconds to register after the push.
wait_ci() {
  local i
  for i in $(seq 1 24); do   # up to 2 minutes for the checks to appear
    gh pr checks "$pr" 2>&1 | grep -qi "no checks reported" || break
    sleep 5
  done
  echo "Waiting for CI on PR #$pr (Ctrl+C is safe; re-run this command later)..."
  gh pr checks "$pr" --watch --fail-fast --interval 20 >/dev/null
}

last_run() {
  gh run list --branch "$branch" --limit 1 --json databaseId -q '.[0].databaseId'
}

if ! ls .github/workflows/*.yml .github/workflows/*.yaml >/dev/null 2>&1; then
  echo "No workflow in .github/workflows: no CI to wait for."
elif ! wait_ci; then
  run=$(last_run)
  if $retry; then
    echo "CI failed. --retry: re-running failed jobs of run $run once..."
    gh run rerun "$run" --failed
    sleep 10
    if wait_ci; then ci_ok=true; else ci_ok=false; fi
  else
    ci_ok=false
  fi
  if ! $ci_ok; then
    run=$(last_run)
    echo
    if $quiet; then
      mkdir -p .pipeline
      gh run view "$run" --log-failed 2>/dev/null | tail -n 80 > ".pipeline/ci-$n.log" || true
      echo "CI FAILED on PR #$pr (run $run). Log: .pipeline/ci-$n.log"
      exit 20
    fi
    echo "CI FAILED on PR #$pr (run $run). Last log lines of the failed steps:"
    gh run view "$run" --log-failed 2>/dev/null | tail -n 40 || true
    cat <<EOF

The PR stays open. Options:
  - Flaky (Testcontainers, network): gh run rerun $run --failed, then re-run this command.
  - Real failure: fix on $branch (or ask Claude with the log above), then re-run this command.
    Reproduce locally first: dotnet test Ecommerce.slnx
  - Give up for now: leave the PR open, or close it with gh pr close $pr.
Full log: gh run view $run --log-failed
EOF
    exit 20
  fi
fi

# 5. Merge: squash, delete remote and local branch, update main.
echo "CI passed. Squash-merging PR #$pr..."
gh pr merge "$pr" --squash --delete-branch
git checkout -q main
git pull -q --ff-only
echo "Merged. On main at $(git log -1 --pretty='%h %s')"
