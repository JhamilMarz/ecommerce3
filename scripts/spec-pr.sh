#!/usr/bin/env bash
# Pushes the current spec branch and opens a pull request against main.
# The PR body is the spec objective plus the last verifier report from specs/reports/.
# Usage: scripts/spec-pr.sh <NN> [footer-line]
# Requires: GitHub CLI (gh), authenticated (gh auth login).
set -euo pipefail

cd "$(git rev-parse --show-toplevel)"

nn="${1:-}"
footer="${2:-}"
if [ -z "$nn" ]; then
  echo "Usage: scripts/spec-pr.sh <NN> [footer-line]" >&2
  exit 2
fi

if ! command -v gh >/dev/null 2>&1; then
  echo "GitHub CLI (gh) is not installed. Install it and run: gh auth login" >&2
  exit 1
fi

spec=$(ls specs/"$nn"-*.md 2>/dev/null | head -n 1 || true)
if [ -z "$spec" ]; then
  echo "Spec not found: specs/$nn-*.md" >&2
  exit 1
fi
slug=$(basename "$spec" .md)
branch="spec-$slug"

current=$(git branch --show-current)
if [ "$current" != "$branch" ]; then
  echo "Current branch is '$current', expected '$branch'." >&2
  exit 1
fi
if [ -n "$(git status --porcelain)" ]; then
  echo "Working tree has uncommitted changes. Commit them first." >&2
  exit 1
fi
if [ -z "$(git log --oneline main..HEAD)" ]; then
  echo "No commits on $branch ahead of main." >&2
  exit 1
fi

title=$(git log -1 --pretty=%s)
objective=$(grep -m1 -E '^> \*\*Objective:\*\*' "$spec" | sed -E 's/^> \*\*Objective:\*\* *//' || true)

report="specs/reports/$slug.md"
verifier=""
if [ -f "$report" ]; then
  # Last "## Verifier" section of the report file.
  verifier=$(awk '/^## Verifier/{buf=""; keep=1} keep{buf=buf $0 "\n"} END{printf "%s", buf}' "$report")
fi

body=$(mktemp)
trap 'rm -f "$body"' EXIT
{
  echo "## Spec"
  echo
  echo "[\`$spec\`]($spec)"
  echo
  [ -n "$objective" ] && echo "**Objective:** $objective" && echo
  if [ -n "$verifier" ]; then
    echo "## Verification"
    echo
    echo "Full history: [\`$report\`]($report)"
    echo
    echo "$verifier" | sed -E 's/^## Verifier/### Verifier/'
    echo
  fi
  [ -n "$footer" ] && echo "$footer"
} > "$body"

git push -u origin "$branch"
gh pr create --base main --head "$branch" --title "$title" --body-file "$body"
