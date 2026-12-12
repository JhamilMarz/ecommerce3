---
name: spec-audit
description: Audits an existing Draft spec against the current code before approval. Runs a mechanical pre-check (scripts/spec-refs.sh), then reviews only the flagged items, asks the user about open decisions, and updates the spec. Use on specs written some time ago, before changing their status to Approved.
disable-model-invocation: true
argument-hint: '<NN | NN-slug>'
allowed-tools: Read, Glob, Grep, Edit, AskUserQuestion, Bash(scripts/spec-lint.sh:*), Bash(scripts/spec-refs.sh:*), Bash(git log:*), Bash(git diff:*), Bash(ls:*), Bash(date:*)
---

# /spec-audit — Audit a spec against the current code

## Session context

Today's date (use it for the `Audited` header line, never guess it):
!`date +%F`

---

A spec is a contract for the `spec-implementer` agent, which follows it literally and makes no decisions. A spec written weeks ago can name files, methods, columns, or error codes that changed since. This skill finds those problems **before** approval, so the implementer does not stop with a GAP halfway.

**Token discipline.** Do not read the codebase broadly. Two scripts do the mechanical checks first. You read only the spec, `CLAUDE.md`, the docs in the spec's `Context` line, and the files the script flags. Read anything else only to resolve a specific finding.

Reply in the language of the user's prompt. Edit the spec in its own language.

## Phase 1 — Locate the spec

`$ARGUMENTS` is a spec number or name (`14`, `14-password-change-and-reset`, or the slug). If it is empty, list the Draft specs in `specs/` and ask which one.

Read the status line:

- **Draft** (any language): continue.
- **Approved**: warn that edits after approval mean the user must re-read the spec. Ask whether to continue.
- **Implemented / Obsolete**: stop. Nothing to audit.

## Phase 2 — Mechanical pre-check

Run `scripts/spec-lint.sh <NN>` and `scripts/spec-refs.sh <NN>`.

`spec-lint.sh` checks the shape of the spec: header, one-sentence objective, 3 to 5 steps, every step names something concrete, no vague wording, criteria tags, required sections, size. Each `FAIL` is a finding; each `WARN` is a finding only if it matters for this spec.

`spec-refs.sh` prints:

1. **Dependencies** and their status.
2. **Files named by the spec that changed** since the baseline date (`Audited` if present, else `Date`).
3. **Names not found in the code**, split into *declared as new* (in `## Nombres nuevos` of the spec or of a dependency: expected, no finding) and *not declared* (to review).
4. **Declared as new but already in code**: a possible overlap with existing code, or a resumed run.

## Phase 3 — Review the flagged items

Read the spec in full and `CLAUDE.md`. Then:

1. **Dependencies.** Each dependency that is not Implemented is a finding. If the dependency is itself a Draft, the spec cannot be approved before it is implemented, or the dependency must be removed.
2. **Changed files.** Read the current version of each flagged file. Check that what the spec assumes about it (signatures, members, behavior, error codes) is still true. Use `git log --since=<baseline> -p -- <file>` when the change is not obvious.
3. **Names not declared.** Review only the *not declared* list. Classify each one:
   - **Undeclared new:** the data model or a plan step creates it, but `## Nombres nuevos` does not list it. Factual fix: add it to `Crea`. A framework or later-spec name: add it to `Externos`.
   - **Stale:** the spec uses it as if it existed. Grep for a likely rename (same stem, similar name). Record the finding with the current name as evidence, or as "removed" if nothing matches.
   - Names created by a Draft dependency are already *declared*; the open dependency itself is the finding (item 1).
   - For *declared as new but already in code*: check whether the spec would create a duplicate (an `overlap` finding) or the code comes from an earlier run of this spec (no finding).
4. **Plan determinism.** The lint already catches vague wording and steps without names. Check what it cannot: every choice in the **blocking** list of `docs/platform/conventions.md`, section "Huecos menores" (contract, SQL, permissions, tenant, config keys, business rules), is decided in the spec. Each blocking choice left open is a finding. Minor choices are not findings: the implementer decides them by convention.
5. **Acceptance criteria.** The lint already checks the tags. Check what it cannot: each criterion is boolean, and its risk class is right (auth, permissions, tenant, money, business states, SQL are always `[crítico]`). A `[manual: ...]` that a command could prove is a finding: propose the `` [cmd] `<command>` ``.
6. **Hard rules** in the plan: check every rule in `CLAUDE.md` (section Hard rules). For schema changes, check the next free script number with `ls modules/<Module>/db/`, and that `MODULE.md` is updated in the same step.
7. **ADRs.** Each ADR in the spec's `ADR` header line must still be `Aceptado` (`grep -m1 Estado docs/adr/<NNNN>-*.md`). An ADR now `Reemplazado por NNNN` or `Obsoleto` is a `rule` finding: the spec must follow the new ADR. Each Decision tagged `cerrada por ADR NNNN` must still match that ADR.
8. **Toolchain verification.** Every version, package id, command, flag, and tool configuration key in the plan and in the criteria has a row in `## Verificación de herramientas` with the exact value, the command run, and the observed result. A missing row is a finding: the fact was not executed (`CLAUDE.md`, hard rule 20). Run `dotnet --version` (and the version command of each other tool the section names): if it differs from the probe line, re-run the recorded commands in a throwaway probe (`mktemp -d`, outside the repo); a different result is a finding. Build and test commands appear only as `scripts/build.sh` and `scripts/test.sh`, except in the spec that creates them.
9. **Size.** Use the lint result (steps, paths). If it fails on size, or the spec touches several unrelated areas, say so. Suggest redesigning it with `/spec-plan "<capability>, redesign of SPEC NN"`. Do not split it here.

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

- **Ready to approve.** The spec has no open findings, `scripts/spec-lint.sh <NN>` has no `FAIL`, and `scripts/spec-refs.sh <NN>` shows 0 *not declared* names. Re-run both after Phase 5 to confirm. Next steps: read it, change the status to Approved, run `/spec-run NN`.
- **Blocked.** List what is still open (for example, a dependency that must be implemented first).

**Stop here.** Do not implement and do not start `/spec-run`.
