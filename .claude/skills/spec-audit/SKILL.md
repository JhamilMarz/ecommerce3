---
name: spec-audit
description: Audits an existing Draft spec against the current code before approval. Runs a mechanical pre-check (scripts/spec-refs.sh), then reviews only the flagged items, asks the user about open decisions, and updates the spec. Use on specs written some time ago, before changing their status to Approved.
disable-model-invocation: true
argument-hint: '<NN | NN-slug>'
allowed-tools: Read, Glob, Grep, Edit, AskUserQuestion, Bash(scripts/spec-refs.sh:*), Bash(git log:*), Bash(git diff:*), Bash(ls:*), Bash(date:*)
---

# /spec-audit — Audit a spec against the current code

## Session context

Today's date (use it for the `Audited` header line, never guess it):
!`date +%F`

---

A spec is a contract for the `spec-implementer` agent, which follows it literally and makes no decisions. A spec written weeks ago can name files, methods, columns, or error codes that changed since. This skill finds those problems **before** approval, so the implementer does not stop with a GAP halfway.

**Token discipline.** Do not read the codebase broadly. A script does the mechanical checks first. You read only the spec, `CLAUDE.md`, the docs in the spec's `Context` line, and the files the script flags. Read anything else only to resolve a specific finding.

Reply in the language of the user's prompt. Edit the spec in its own language.

## Phase 1 — Locate the spec

`$ARGUMENTS` is a spec number or name (`14`, `14-password-change-and-reset`, or the slug). If it is empty, list the Draft specs in `specs/` and ask which one.

Read the status line:

- **Draft** (any language): continue.
- **Approved**: warn that edits after approval mean the user must re-read the spec. Ask whether to continue.
- **Implemented / Obsolete**: stop. Nothing to audit.

## Phase 2 — Mechanical pre-check

Run `scripts/spec-refs.sh <NN>`. It prints:

1. **Dependencies** and their status.
2. **Files named by the spec that changed** since the baseline date (`Audited` if present, else `Date`).
3. **Names not found in the code**: each one is either new (the spec creates it) or stale (the spec assumes it exists, but it does not).

## Phase 3 — Review the flagged items

Read the spec in full and `CLAUDE.md`. Then:

1. **Dependencies.** Each dependency that is not Implemented is a finding. If the dependency is itself a Draft, the spec cannot be approved before it is implemented, or the dependency must be removed.
2. **Changed files.** Read the current version of each flagged file. Check that what the spec assumes about it (signatures, members, behavior, error codes) is still true. Use `git log --since=<baseline> -p -- <file>` when the change is not obvious.
3. **Names not found.** Classify each one:
   - **New:** the data model or a plan step creates it. No finding.
   - **Stale:** the spec uses it as if it existed. Grep for a likely rename (same stem, similar name). Record the finding with the current name as evidence, or as "removed" if nothing matches.
   - Names created by a Draft dependency (e.g. a type introduced by another unimplemented spec) are a dependency finding, not a stale name.
4. **Plan determinism.** For each implementation step, check that it names exact files, types, endpoints, status codes, and error codes. Each place where the implementer would have to choose is a finding.
5. **Acceptance criteria.** Each criterion is boolean, has a risk class (`[crítico]`, `[alto]`, `[normal]`) and a tag `[test] <location>`, `[manual: reason]`, or `[n/a: reason]`. Tests are mandatory for every `[crítico]` and `[alto]` item and for bug fixes (`docs/platform/testing.md`). A criterion in the wrong risk class is a finding (auth, permissions, tenant, money, business states, SQL are always `[crítico]`).
6. **Hard rules** in the plan: check every rule in `CLAUDE.md` (section Hard rules). For schema changes, check the next free script number with `ls modules/<Module>/db/`, and that `MODULE.md` is updated in the same step.
7. **ADRs.** Each ADR in the spec's `ADR` header line must still be `Aceptado` (`grep -m1 Estado docs/adr/<NNNN>-*.md`). An ADR now `Reemplazado por NNNN` or `Obsoleto` is a `rule` finding: the spec must follow the new ADR. Each Decision tagged `cerrada por ADR NNNN` must still match that ADR.
8. **Size.** If the plan has more than about 8 steps, or touches several unrelated areas, say so. Suggest redesigning it with `/spec-plan "<capability>, redesign of SPEC NN"`. Do not split it here.

## Phase 4 — Report findings

Show a numbered list:

```
## SPEC NN — audit findings

| # | Type | Where in the spec | Problem | Evidence | Proposed fix |
|---|------|-------------------|---------|----------|--------------|
| 1 | stale | Step 2 | `GetByEmail` was renamed | IUserRepository.cs:14 `GetByEmailAsync` | rename in spec |
| 2 | ambiguous | Step 5 | token lifetime not defined | — | needs decision |
```

Types: `stale`, `dependency`, `ambiguous`, `criterion`, `rule`, `overlap`, `size`.

Then split the findings into two groups:

- **Factual fixes:** the code answers them (renames, current migration number, current error code). List them and apply them in Phase 5 unless the user objects.
- **Decisions:** the user must choose. Ask them in blocks of 3 to 5 with `AskUserQuestion`. Put your recommendation first and label it "(Recommended)". Give 2 to 4 concrete options.

If there are no findings, say so and go to Phase 5.

## Phase 5 — Update the spec

- Apply the factual fixes and the user's decisions.
- Record each decision in the spec's Decisions section, with a one-line reason.
- Add or update this header line, after `Date`: `> **Audited:** <today's date>`. The next audit uses it as the baseline.
- Never change the status. The user moves the spec to Approved.
- Never edit code, other specs, or other docs. If a finding needs another spec changed (for example, a dependency), tell the user.

## Phase 6 — Verdict and stop

Show one of:

- **Ready to approve.** The spec has no open findings. Next steps: read it, change the status to Approved, run `/spec-run NN`.
- **Blocked.** List what is still open (for example, a dependency that must be implemented first).

**Stop here.** Do not implement and do not start `/spec-run`.
