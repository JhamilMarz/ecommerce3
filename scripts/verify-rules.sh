#!/usr/bin/env bash
# Mechanical check of the CLAUDE.md hard rules on the current branch's changes against a base branch
# (committed, uncommitted and untracked). Heuristic: FAIL = almost certainly a violation,
# WARN = needs a human/verifier look.
#
# Generic by design (ADR 0016): modules are discovered by convention (modules/*/), never by name,
# so the same script works in this repository and in an isolated module repository.
#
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
on_base() { git cat-file -e "$base:$1" 2>/dev/null; }

# Added lines of a file (whole file if untracked).
added_lines() {
  if git ls-files --error-unmatch -- "$1" >/dev/null 2>&1; then
    git diff -U0 "$base" -- "$1" | grep -E '^\+[^+]' | sed 's/^+//'
  else
    cat -- "$1"
  fi
}

# Module name of a path under modules/<Module>/, empty otherwise.
module_of() { echo "$1" | sed -nE 's#^modules/([^/]+)/.*#\1#p'; }

all_modules=$(ls -d modules/*/ 2>/dev/null | sed -E 's#modules/##; s#/$##')

echo "Base: $base"
echo "Changed files: $(echo "$changed" | wc -l | tr -d ' ')"
echo "Modules: $(echo "$all_modules" | paste -sd' ' -)"
echo

# Rule 1. Module independence: a module references only platform and other modules' Contracts.
for f in $(echo "$changed" | grep -E '^modules/[^/]+/.*\.(cs|csproj)$'); do
  [ -f "$f" ] || continue
  module=$(module_of "$f")
  others=$(echo "$all_modules" | grep -vxF "$module" | paste -sd'|' -)
  [ -z "$others" ] && continue
  # Any reference to Ecommerce.<Other>.<Layer> where Layer is not Contracts.
  refs=$(added_lines "$f" | grep -oE "Ecommerce\.($others)\.[A-Za-z]+" | grep -vE '\.Contracts$' | sort -u)
  # Project references to another module's folder that are not its Contracts project.
  if [[ "$f" == *.csproj ]]; then
    refs+=$'\n'$(added_lines "$f" | grep -oE "modules[/\\\\]($others)[/\\\\][^\"]+" | grep -vE '\.Contracts\.csproj$')
  fi
  while read -r ref; do
    [ -n "$ref" ] && fail "module independence (rule 1): $f references $ref"
  done <<< "$refs"
done

# Rules 7, 8, 9. Endpoints.
for f in $(echo "$changed" | grep -E '^modules/[^/]+/src/.*Endpoint\.cs$'); do
  [ -f "$f" ] || continue
  while IFS=: read -r line text; do
    [ -z "$line" ] && continue
    echo "$text" | grep -q '\[FromBody\]' || fail "[FromBody] missing (rule 7): $f:$line"
  done < <(grep -nE '\b[A-Z][A-Za-z0-9]*Request request\b' "$f")
  if grep -qE '\.Map(Get|Post|Put|Patch|Delete)\(' "$f"; then
    grep -q '\.WithName(' "$f" || fail "endpoint without .WithName (rule 8): $f"
    grep -q '\.WithSummary(' "$f" || fail "endpoint without .WithSummary (rule 8): $f"
    grep -qE '\.(RequirePermission|AllowAnonymous)\(' "$f" ||
      fail "endpoint without .RequirePermission or .AllowAnonymous (rule 8): $f"
  fi
  # Tenant id received from the caller: route segment, lambda parameter, or header.
  if grep -qiE '\{tenantId|\bGuid\??\s+tenantId\b|X-Tenant' "$f"; then
    fail "module endpoint receives a tenant id (rule 9): $f"
  fi
done
for f in $(echo "$changed" | grep -E '^modules/[^/]+/src/.*Request\.cs$'); do
  [ -f "$f" ] || continue
  grep -qE '\bTenantId\b' "$f" && fail "request DTO carries TenantId (rule 9): $f"
done

# Rule 10. Handlers return Result<T>, never Results.* / IResult.
for f in $(echo "$changed" | grep -E '^modules/[^/]+/src/.*Handler\.cs$'); do
  [ -f "$f" ] || continue
  added_lines "$f" | grep -qE '\bResults\.[A-Z]|\bTypedResults\.|\bIResult\b' &&
    fail "handler returns Results.* / IResult (rule 10): $f"
done

# Rule 12. Modules never read claims or auth headers.
for f in $(echo "$changed" | grep -E '^modules/[^/]+/src/.*\.cs$'); do
  [ -f "$f" ] || continue
  added_lines "$f" | grep -qE 'HttpContext\.User|ClaimsPrincipal|\.Claims\b|FindFirst(Value)?\(|Headers\["Authorization"\]' &&
    fail "module reads claims or auth headers; use ICurrentUser / ITenantContext (rule 12): $f"
done

# Rule 13. Static mutable state (heuristic) in platform, modules and host.
for f in $(echo "$changed" | grep -E '^(platform|modules|host)/.*/src/.*\.cs$|^host/.*\.cs$'); do
  [ -f "$f" ] || continue
  while IFS= read -r l; do
    [ -n "$l" ] && warn "static mutable field? (rule 13) $f: $(echo "$l" | sed 's/^ *//')"
  done < <(added_lines "$f" | grep -E '^\s*(public|private|internal|protected)?\s*static\s' |
    grep -vE '\b(readonly|const|class|record|struct|interface|enum|extern|partial)\b|\(|=>')
  added_lines "$f" | grep -qE '\bIMemoryCache\b|\bMemoryCache\b' &&
    warn "direct IMemoryCache use; use the platform HybridCache helper (rule 13): $f"
done

# Rule 5. Schema scripts per module: sequential, unique, never edited once on base, MODULE.md updated.
for module in $all_modules; do
  dir="modules/$module/db"
  [ -d "$dir" ] || continue
  dupes=$(ls "$dir" | grep -oE '^[0-9]{3}' | sort | uniq -d)
  [ -n "$dupes" ] && fail "duplicate script numbers in $dir: $dupes"
  for f in $(echo "$changed" | grep -E "^$dir/[0-9]{3}__.*\.sql$"); do
    echo "$added_files" | grep -qxF "$f" || { on_base "$f" && fail "script already on $base was edited (rule 5): $f"; }
  done
  new=$(echo "$added_files" | grep -E "^$dir/[0-9]{3}__.*\.sql$" || true)
  [ -z "$new" ] && continue
  has_changed "modules/$module/MODULE.md" || fail "schema script added without MODULE.md update (rule 5): $(echo "$new" | paste -sd' ' -)"
  base_max=$(git ls-tree --name-only "$base" "$dir/" 2>/dev/null | sed 's#.*/##' | grep -oE '^[0-9]{3}' | sort -n | tail -n 1)
  expected=$((10#${base_max:-0} + 1))
  for n in $(echo "$new" | sed 's#.*/##' | grep -oE '^[0-9]{3}' | sort -n); do
    [ $((10#$n)) -eq "$expected" ] || fail "script number $n out of sequence in $dir (expected $(printf '%03d' "$expected"))"
    expected=$((expected + 1))
  done
done
for f in $(echo "$changed" | grep -E '\.sql$' | grep -vE '^modules/[^/]+/db/[0-9]{3}__[a-z0-9_]+\.sql$|^docker/'); do
  fail "SQL script outside modules/<Module>/db/NNN__slug.sql (rule 5): $f"
done

# Rule 11. New error codes documented (module: MODULE.md; platform: docs/platform/api-contract.md).
for f in $(echo "$changed" | grep -E '^(modules/[^/]+|platform)/src/.*\.cs$'); do
  [ -f "$f" ] || continue
  module=$(module_of "$f")
  if [ -n "$module" ]; then
    prefix="$module"; doc="modules/$module/MODULE.md"
  else
    prefix="Platform"; doc="docs/platform/api-contract.md"
  fi
  for code in $(added_lines "$f" | grep -oE "\"$prefix\.[A-Z][A-Za-z]+\"" | tr -d '"' | sort -u); do
    grep -qsF "$code" "$doc" || fail "error code not documented in $doc (rule 11): $code ($f)"
  done
done

# Rule 16. NuGet versions only in Directory.Packages.props.
for f in $(echo "$changed" | grep -E '\.csproj$'); do
  [ -f "$f" ] || continue
  added_lines "$f" | grep -qE '<PackageReference[^>]*Version=' &&
    fail "PackageReference with Version in a .csproj; use Directory.Packages.props (rule 16): $f"
done

# Every module has a MODULE.md.
for module in $all_modules; do
  [ -f "modules/$module/MODULE.md" ] || fail "modules/$module has no MODULE.md"
done

echo
echo "Summary: $fails FAIL, $warns WARN"
[ "$fails" -eq 0 ]
