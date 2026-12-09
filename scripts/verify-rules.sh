#!/usr/bin/env bash
# Mechanical check of the CLAUDE.md hard rules on the current branch's changes against main
# (committed, uncommitted and untracked). Heuristic: FAIL = almost certainly a violation,
# WARN = needs a human/verifier look.
# Usage: scripts/verify-rules.sh [base-branch]   (default: main)
# Exit code: 1 if any FAIL, else 0.
set -uo pipefail

cd "$(git rev-parse --show-toplevel)"
base="${1:-main}"

fails=0
warns=0
fail() { echo "FAIL  $*"; fails=$((fails + 1)); }
warn() { echo "WARN  $*"; warns=$((warns + 1)); }

# Changed files vs base, plus untracked files. Deleted files are skipped.
changed=$( { git diff --name-only --diff-filter=d "$base"; git ls-files --others --exclude-standard; } | sort -u)
if [ -z "$changed" ]; then
  echo "No changes against $base."
  exit 0
fi
added_files=$( { git diff --name-only --diff-filter=A "$base"; git ls-files --others --exclude-standard; } | sort -u)

has_changed() { echo "$changed" | grep -qxF -- "$1"; }

# Added lines of a file (whole file if untracked).
added_lines() {
  if git ls-files --error-unmatch -- "$1" >/dev/null 2>&1; then
    git diff -U0 "$base" -- "$1" | grep -E '^\+[^+]' | sed 's/^+//'
  else
    cat -- "$1"
  fi
}

echo "Base: $base"
echo "Changed files: $(echo "$changed" | wc -l | tr -d ' ')"
echo

# 1. Module independence: no reference to another module.
for f in $(echo "$changed" | grep -E '^src/Modules/[^/]+/.*\.(cs|csproj)$'); do
  module=$(echo "$f" | cut -d/ -f3)
  others=$(ls src/Modules | grep -vxF "$module" | paste -sd'|' -)
  [ -z "$others" ] && continue
  if added_lines "$f" | grep -qE "Ecommerce\.($others)\b|Modules[/\\\\]($others)[/\\\\]"; then
    fail "module independence: $f references another module ($others)"
  fi
done
for f in $(echo "$changed" | grep -E '^tests/.*\.csproj$'); do
  case "$f" in
    tests/Ecommerce.TestSupport/*)
      grep -qE 'Modules[/\\]' "$f" && fail "test independence: $f (TestSupport) references a module" ;;
    tests/Ecommerce.Products.Tests/*)
      grep -qE 'Identity' "$f" && fail "test independence: $f (Products.Tests) references Identity" ;;
  esac
done

# True if the endpoint takes a TenantId from the caller: a TenantId property in the feature's
# Request DTO, a {tenantId} route segment, or a Guid tenantId lambda parameter (route/query).
# A tenantId read from the JWT claim (e.g. `out var tenantId`, `out Guid tenantId`) does not count.
receives_tenant_id() {
  local f=$1 d
  d=$(dirname "$f")
  grep -qsE '\bTenantId\b' "$d"/*Request.cs && return 0
  grep -qiE '\{tenantId' "$f" && return 0
  grep -E '\bGuid\??\s+tenantId\b' "$f" | grep -qvE '\bout\s+Guid' && return 0
  return 1
}

# 2. Endpoints: [FromBody] on request DTOs, WithName/WithSummary, tenant check.
for f in $(echo "$changed" | grep -E 'Endpoint\.cs$'); do
  [ -f "$f" ] || continue
  while IFS=: read -r line text; do
    [ -z "$line" ] && continue
    echo "$text" | grep -q '\[FromBody\]' || fail "[FromBody] missing: $f:$line"
  done < <(grep -nE '\b[A-Z][A-Za-z0-9]*Request request\b' "$f")
  if grep -qE '\.Map(Get|Post|Put|Patch|Delete)\(' "$f"; then
    grep -q '\.WithName(' "$f" || fail "endpoint without .WithName: $f"
    grep -q '\.WithSummary(' "$f" || fail "endpoint without .WithSummary: $f"
  fi
  if receives_tenant_id "$f"; then
    if grep -q 'TenantAccess\.Check' "$f"; then
      has_changed tests/Ecommerce.Identity.Tests/Integration/Authorization/TenantAccessMatrixTests.cs ||
        warn "tenant endpoint changed but TenantAccessMatrixTests.cs did not: $f (check the matrix entry)"
    elif grep -qE '\.(RequirePermission|RequireAuthorization)\(' "$f"; then
      fail "endpoint receives TenantId without TenantAccess.Check: $f"
    else
      warn "anonymous endpoint receives TenantId (pre-auth, no JWT to check against?): $f"
    fi
  fi
done

# 3. Handlers never return raw Results.*
for f in $(echo "$changed" | grep -E 'Handler\.cs$'); do
  [ -f "$f" ] || continue
  added_lines "$f" | grep -qE '\bResults\.(Ok|BadRequest|NotFound|Problem|StatusCode|Created|NoContent|Unauthorized|Forbid)' &&
    fail "handler returns raw Results.*: $f"
done

# 4. New handlers registered in the module's DependencyInjection.cs.
for f in $(echo "$added_files" | grep -E '^src/Modules/[^/]+/.*Handler\.cs$'); do
  [ -f "$f" ] || continue
  module_dir=$(echo "$f" | cut -d/ -f1-4)
  di=$(find "$module_dir" -name DependencyInjection.cs -path '*Infrastructure*' | head -n 1)
  for cls in $(grep -oE 'class [A-Z][A-Za-z0-9]*Handler\b' "$f" | awk '{print $2}'); do
    [ -n "$di" ] && grep -qw "$cls" "$di" || fail "handler not registered in DI: $cls ($f)"
  done
done

# 5. Static mutable state (heuristic).
for f in $(echo "$changed" | grep -E '^src/.*\.cs$'); do
  [ -f "$f" ] || continue
  while IFS= read -r l; do
    [ -n "$l" ] && warn "static mutable field? $f: $(echo "$l" | sed 's/^ *//')"
  done < <(added_lines "$f" | grep -E '^\s*(public|private|internal|protected)?\s*static\s' |
    grep -vE '\b(readonly|const|class|record|struct|interface|enum|extern)\b|\(|=>')
done

# 6. Schema scripts: ContextBD.md updated, numbering sequential and unique.
new_schema=$(echo "$added_files" | grep -E '^Notes/Scripts/[0-9]{3}__.*\.sql$' || true)
if [ -n "$new_schema" ] && ! has_changed ContextBD.md; then
  fail "schema script added without ContextBD.md update: $(echo "$new_schema" | paste -sd' ' -)"
fi
dupes=$(ls Notes/Scripts | grep -oE '^[0-9]{3}' | sort | uniq -d)
[ -n "$dupes" ] && fail "duplicate script numbers in Notes/Scripts: $dupes"
base_max=$(git ls-tree --name-only "$base" Notes/Scripts/ | sed 's#.*/##' | grep -oE '^[0-9]{3}' | sort -n | tail -n 1)
expected=$((10#${base_max:-0} + 1))
for n in $(echo "$added_files" | grep -E '^Notes/Scripts/[0-9]{3}' | sed 's#.*/##' | grep -oE '^[0-9]{3}' | sort -n); do
  [ $((10#$n)) -eq "$expected" ] || fail "script number $n out of sequence (expected $(printf '%03d' "$expected"))"
  expected=$((expected + 1))
done

# 7. New error codes documented in the i18n contract.
for f in $(echo "$changed" | grep -E '^src/Modules/.*\.cs$'); do
  [ -f "$f" ] || continue
  for code in $(added_lines "$f" | grep -oE '"(Identity|Products|Server)\.[A-Z][A-Za-z]+"' | tr -d '"' | sort -u); do
    grep -qF "$code" Notes/ApiI18nContract.md || fail "error code not in Notes/ApiI18nContract.md: $code ($f)"
  done
done

echo
echo "Summary: $fails FAIL, $warns WARN"
[ "$fails" -eq 0 ]
