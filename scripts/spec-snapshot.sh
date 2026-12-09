#!/usr/bin/env bash
# Prints a git tree hash of the current working tree (tracked + untracked, respecting .gitignore)
# without touching the real index, HEAD, or files. Used by /spec-run to diff between rounds:
#   git diff <snapshot-round-1> <snapshot-round-2>
set -euo pipefail

cd "$(git rev-parse --show-toplevel)"
tmp_index=$(mktemp)
trap 'rm -f "$tmp_index"' EXIT

cp "$(git rev-parse --git-path index)" "$tmp_index"
GIT_INDEX_FILE="$tmp_index" git add -A
GIT_INDEX_FILE="$tmp_index" git write-tree
