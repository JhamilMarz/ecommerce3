---
name: spec-plan
description: Designs a capability through clarifying questions (like /spec) and writes it as several small specs instead of one medium spec. The input can be a capability description, one or more accepted ADRs (e.g. 'ADR 0010' or 'ADR 0007, 0016'), a ROADMAP group (e.g. 'grupo 1'), or an existing spec to redesign. ADR decisions are taken as closed. Use before implementing a feature with /spec-run.
disable-model-invocation: true
argument-hint: '<capability description | ADR NNNN[, NNNN] | grupo N>'
allowed-tools: Read, Glob, Grep, Write, Edit, AskUserQuestion, Bash(scripts/spec-lint.sh:*), Bash(scripts/spec-refs.sh:*), Bash(grep:*), Bash(ls:*), Bash(cat:*), Bash(date:*), Bash(git log:*), Bash(git status:*), Bash(mktemp:*), Bash(mkdir:*), Bash(dotnet:*), Bash(docker:*), Bash(docker compose:*)
---

# /spec-plan — Capability planner that writes small specs

## Session context

Today's date (use it for every spec header, never guess it):
!`date +%F`

Existing specs and their status:
!`grep -H -m1 -E "\*\*(Status|Estado):\*\*" specs/*.md 2>/dev/null || echo "No specs yet"`

ADRs and their status:
!`grep -H -m1 -E "\*\*Estado:\*\*" docs/adr/[0-9]*.md 2>/dev/null || echo "No ADRs yet"`

---

This skill follows the same method as `/spec`: **ask before writing, never assume, never write code.** The difference is the output. Instead of one medium spec, it writes **several small specs**. Each small spec is implemented by the `spec-implementer` agent, audited by the `spec-verifier` agent, and merged as its own pull request through `/spec-run`.

The implementer follows the spec literally and makes no design decisions. Every decision must therefore be in the spec. A gap in the spec becomes a blocked implementation later.

**Decided is not the same as verified.** An ADR or an answer decides *what* to use. Only running it proves *how* it works in this repo's toolchain today. Every external fact a spec names is executed in Phase 2b before the spec is written (hard rule 20 of `CLAUDE.md`). Model memory about tools, packages, versions, flags, and defaults is never evidence: tools change between versions, and a fact from memory becomes a stopped pipeline later.

Reply in the language of the user's prompt. Write the specs in the language of the existing specs.

## Arguments

`$ARGUMENTS` takes one of these forms. If it is empty, ask for a one-sentence description, an ADR number, or a ROADMAP group.

| Form | Example | What to do |
|------|---------|------------|
| Capability description | `"password change and reset"` | Find the ADRs that touch it in `docs/adr/README.md` and read them in Phase 1. |
| One or more ADRs | `ADR 0010`, `ADR 0007, 0016`, `0010` | These ADRs are the **source** of the capability. Read each one in full. The capability is "implement the decisions of these ADRs"; derive its one-sentence description from them and confirm it with the user in Phase 2. |
| ROADMAP group | `grupo 1`, `group 3` | Read that row of the order table in `ROADMAP.md`. The capability is its description; its ADR column lists the source ADRs. |
| Redesign of a spec | `"redesign of SPEC 17"` | Read that spec as context. Do not change its status; the user decides whether it becomes Obsolete. |

Forms can be combined (`grupo 2 sin validación`, `ADR 0008 solo outbox`): the extra words narrow the scope.

### ADR rules

- Every source ADR must have status `Aceptado` (see the ADR list in the session context). If one is `Propuesto`, stop and say: accept it first, or plan without it. Never plan from a `Reemplazado` or `Obsoleto` ADR; follow the ADR that replaces it.
- An ADR decides **why** and **what**; it is never detailed enough for the implementer. Turn each decision into exact files, types, names, codes, and tests. Ask only for what the ADR leaves open.
- A decision in an ADR is closed. Do not ask about it and do not change it. If the user wants to change it, stop and propose a new ADR that replaces it.
- An ADR may cover more than one capability (for example ADR 0019 covers several workflows). Plan only the part the arguments or the ROADMAP group name; list the rest under "Out of this capability".

## What a small spec is

A small spec is the unit of one branch, one implementer run, one verifier run, and one pull request.

- **Mergeable alone.** After merging it, `main` builds, tests pass, and the change makes sense by itself. If a part cannot leave `main` working and meaningful on its own, it is a step inside a spec, not a separate spec.
- **3 to 5 implementation steps.** `scripts/spec-lint.sh` fails outside that range.
- **Reviewable in one sitting.** About 15 to 25 distinct paths named, tests included. The lint warns above 25 and fails above 35.
- **One objective sentence.** If the objective needs two sentences, split it. The lint fails otherwise.
- **Deterministic plan.** Each step names the exact files, types, methods, endpoints, HTTP status codes, error codes, tables, and columns. Decide in the spec everything in the **blocking** list of `docs/platform/conventions.md`, section "Huecos menores"; the implementer decides only the **minor** items, by convention. No vague wording in the plan (`TBD`, `por definir`, `a elegir`, `o similar`, `etc.`, `si es necesario`, `?`): the lint fails on it.
- **Machine-checkable.** Every criterion the pipeline can check without a person: a `[test]`, or a `` [cmd] `<command>` `` for infrastructure and configuration. `[manual: ...]` only when no command can prove it.

## Phase 1 — Context

Read, in this order:

1. `CLAUDE.md` (hard rules and conventions).
2. `ROADMAP.md` (what exists, what is pending, the proposed order).
3. `docs/adr/README.md`, then every source ADR in full (see Arguments), then every other ADR the capability touches. Make a list of the concrete decisions in the source ADRs: you will map each one to a spec in Phase 3.
4. The two most recent specs, to copy their language, headings, status words, and criteria tags.
5. Only the context docs the capability touches, using the document map in `CLAUDE.md`: `docs/platform/conventions.md`, `docs/platform/identity-tenancy.md`, `docs/platform/api-contract.md`, `docs/platform/testing.md`, and the `modules/<Module>/MODULE.md` of each module the capability touches. A new module starts from `docs/platform/module-template.md`.
6. The existing code the capability touches. Use Grep and Glob to confirm that every name you will write in a spec exists, with the signature you expect.

## Phase 2 — Questions

Same rules as `/spec`:

- Ask in blocks of 3 to 5 questions. Wait for the answers before the next block.
- Use `AskUserQuestion` for multiple-choice questions. Put your recommendation first and label it "(Recommended)". Give 2 to 4 concrete options.
- Ask concrete questions, not open ones.
- Do not ask what the code, the ADRs, or the docs already answer. State the answer instead.
- If an answer opens a large new area, propose to leave it out of this capability and record it in `ROADMAP.md`.

Always consider these categories:

- **Scope:** what is in, what is out, what is deferred.
- **Data:** new tables, columns, constraints, `modules/<Module>/db/NNN__slug.sql` scripts, seed data.
- **Contract:** endpoints, request and response shapes, status codes, error codes.
- **Security:** permissions (`<module>.<resource>.<action>`, roles that grant them), tenant isolation (tenant only from `ITenantContext`), anti-enumeration, sensitive data in logs.
- **Integration:** which modules change; `Contracts` interfaces or integration events used; Standalone mode and the Host must keep working.
- **Failure cases:** what happens when a dependency (database, SMTP, ...) fails.
- **Tests:** risk class of each criterion (`[crítico]`, `[alto]`, `[normal]`, see `docs/platform/testing.md`), which are `[test]`, and where the tests live.
- **Closed decisions:** decisions already taken that must not be reopened.

Stop asking only when, **for every small spec you plan to write**, you can answer without assuming anything:

1. Which files appear or change?
2. What is the first executable step, and what is the last?
3. How is each acceptance criterion verified?
4. Which external facts does it rely on? Each one goes to Phase 2b.

## Phase 2b — Toolchain verification

Goal: no spec states an external fact that nobody has executed. Do this before the breakdown, because a result can change the breakdown or raise a new question.

**What counts as an external fact.** Anything the spec takes from outside the repo's own code:

- SDK, runtime, and tool versions; the version files that pin them.
- Package ids and exact versions.
- Commands, subcommands, and flags the spec, a `[cmd]` criterion, a script, CI, or `CLAUDE.md` (Commands) will run.
- Keys of tool configuration files, and project properties a tool requires.
- Output of a tool that a script or a criterion parses.
- Behavior of two or more tools used together (for example a test framework with its runner and its coverage tool).

**How to verify.**

1. List every external fact of every planned spec. Include the commands of `CLAUDE.md` (Commands) the group creates or relies on: they are hypotheses until a probe runs them.
2. Create a throwaway probe outside the repo (`mktemp -d`). Never in the repo; it is not product code and is never committed.
3. In the probe, build the smallest setup that reproduces what the spec will do: same SDK, same packages and versions, same configuration files, same commands. Resolve versions with the ecosystem's own tool against the real package source, and pin the exact result. Run every command exactly as the spec will write it, and record exit code and the decisive output lines.
4. If the needed tool is not available on this machine (for example a service that needs Docker and Docker is not running), say so and ask the user to make it available. Do not write the fact from memory.
5. Read the result:
   - It works as planned: record it.
   - It works only with a different command, flag, package, or setting: the fact changes. If an ADR or an answer already decides the *what* and this is only the *how*, record the working form. If the change touches what an ADR decided, stop and propose a new ADR. If it opens a choice the ADRs and answers do not settle, go back to Phase 2 and ask, with the probe output as evidence.
   - It fails and no form works: stop and tell the user. The capability cannot be planned as is.
6. Delete the probe when the group is written.

**Wrappers.** Build and test run only through `scripts/build.sh` and `scripts/test.sh` (see `CLAUDE.md`, Commands). The spec that creates the solution creates both, with the exact invocation the probe proved, including how to run one test. Later specs never write the build or test tool's command directly: they use the wrappers.

**Freshness.** Record the date and the tool versions of the probe in the spec. If the planning session spans days, or the SDK on the machine changes, run the probe again before Phase 4.

## Phase 3 — Breakdown proposal

Before writing any file, propose the breakdown and wait for approval. Show:

```
Capability: <name>

| # | SPEC | Slug | Objective (one sentence) | Depends on | Steps | Approx. files |
|---|------|------|--------------------------|------------|-------|---------------|
| 1 | NN   | ...  | ...                      | ...        | 3     | ~15           |
| 2 | NN+1 | ...  | ...                      | SPEC NN    | 4     | ~20           |

Order: NN → NN+1 → ...
Shared decisions: recorded in SPEC NN, referenced by the others.
Toolchain: probe of <date>, <tool versions>; <N> external facts verified, 0 open.
Out of this capability: ...
```

When the capability comes from ADRs, add a coverage table under the breakdown:

```
| ADR decision (short) | Covered by | Note |
|----------------------|------------|------|
| 0010: ProblemDetails with `code` | SPEC NN | |
| 0010: API versioning `/api/v1` | SPEC NN+1 | |
| 0010: OpenAPI generation | — | deferred to ROADMAP gap |
```

Every decision of the source ADRs appears in this table: covered by a spec, or explicitly deferred.

Rules for the breakdown:

- Numbers are sequential, starting after the highest existing spec number.
- Order the specs so each one depends only on specs that come before it or are already Implemented.
- Put decisions shared by several specs in the first spec of the group. The other specs reference them ("Decisiones comunes: ver SPEC NN") instead of repeating them. If a decision is architectural, propose an ADR instead.
- **Quality limit per session:** if the breakdown has more than about 8 specs, propose writing the first group now and recording the rest in `ROADMAP.md` for another session. Attention drops in long sessions, and the last specs get less rigor than the first ones.

Ask: "Does this breakdown stay as is, or do you want to change it?" Apply changes and show the table again. Do not write files until the user approves.

## Phase 4 — Write the specs

Write every spec in the group as `specs/NN-slug.md`. Do not ask for confirmation per file.

Follow the structure of `.claude/skills/spec/template.md` and the headings of the existing specs. Each spec has:

1. **Header**:
   ```
   # SPEC NN — <title>

   > **Status:** <the repo's Draft word>
   > **Depends on:** SPEC ..., or "ninguno"
   > **Part of:** <capability> (SPEC NN–MM)
   > **Date:** <date from session context>
   > **Objective:** <one sentence>
   > **ADR:** <source ADRs and other ADRs the spec implements, e.g. 0010, 0016; or "ninguno">
   > **Context:** <the docs the implementer must read: docs/platform/*.md, modules/<Module>/MODULE.md>
   ```
   Keep the labels in English (the scripts parse them). Values and body in Spanish (see `CLAUDE.md`, Language).
2. **Why** (only if not obvious).
3. **Scope**: In, and Out. The Out list names the sibling specs that cover the excluded parts.
4. **Data model**: concrete names, or an explicit "no new data".
5. **New names** (`## Nombres nuevos`): every name the spec creates (files, projects, types, members, tests, tables, codes, permissions), in backticks, as `- Crea: ...`. Names the spec mentions but does not create (framework types, packages, names of later specs) go in `- Externos (framework, o fuera de esta spec; no se crean aquí): ...`. `scripts/spec-refs.sh` treats every declared name as expected in this spec and in the specs that depend on it, so a missing name that is not declared is a real finding. Write `ninguno` only if the spec creates nothing.
6. **Implementation plan**: 3 to 5 steps. Each step leaves the build green and ends with its tests green. Each step names exact files and names.
7. **Acceptance criteria**: boolean checklist. Each item has a risk class and a verification tag: `- [ ] [crítico|alto|normal] <criterion> — [test] <test location>` (or `` [cmd] `<command>` ``, `[manual: reason]`, `[n/a: reason]`; see `docs/platform/testing.md`). Every `[crítico]` and `[alto]` item, and every bug fix, needs `[test]` (or `[cmd]` when there is no .NET code to test). Always include build, full test-suite, and `scripts/verify-rules.sh` criteria. When the spec changes a module's schema, permissions, menu, endpoints, error codes, or events, include a criterion for the `MODULE.md` update.
8. **Toolchain verification** (`## Verificación de herramientas`): a table with one row per external fact of this spec: fact, exact command run in the probe, observed result (exit code and the decisive output line), and a line with the probe date and tool versions. Every version, package id, command, flag, and configuration key in the plan and in the criteria appears here with an exact value. If the spec has no external fact, write `ninguno` and the reason. Facts already verified in an earlier spec of the group are referenced ("ver SPEC NN"), not repeated.
9. **Decisions**: Yes/No with a reason. The first spec of the group holds the shared decisions. A decision that comes from an ADR is written as `**Sí:** <decision> — cerrada por ADR NNNN`, so the verifier and later audits know it is not open.
10. **Risks** (only if relevant).
11. **What is not in this spec**.

Before saving, check each spec against every hard rule in `CLAUDE.md` (section Hard rules). In particular: a schema change is a `modules/<Module>/db/NNN__slug.sql` script plus the `MODULE.md` update in the same step; new error codes go in `MODULE.md`; every endpoint gets the minimum test set (rule 17).

Then run the mechanical checks on the whole group and fix every problem before Phase 5:

- `scripts/spec-lint.sh <first NN>-<last NN>`: no `FAIL`. A `WARN` stays only with a reason (say it in Phase 6).
- `scripts/spec-refs.sh <NN>` for each spec: `not declared` must be 0. Each name listed there is either missing from `## Nombres nuevos` (add it to `Crea` or `Externos`) or stale (fix the spec).

Every new spec is in Draft status. Never mark a spec as Approved. The user does that after reading it.

## Phase 5 — Update the roadmap

Spec status is not tracked in `ROADMAP.md`; `scripts/spec-status.sh` reads it from the spec headers. Only:

- If the capability closes a gap listed in `ROADMAP.md`, note there which specs cover it.
- If part of the capability was deferred to another session, record it under the gaps section.
- If an ADR decision was deferred in the coverage table, record it under the gaps section with the ADR number.

## Phase 6 — Confirm and stop

Show:

- The list of created files.
- The `Result` line of `scripts/spec-lint.sh` for each spec, and the reason for any `WARN`.
- Reminder: all new specs are Draft. Read them and change each status to Approved when ready.
- Next step: `/spec-run NN` for the first spec of the group, once it is Approved.

**Stop here.** Do not implement, do not write code, do not start `/spec-run`.

## Hard rules

- Never write code in the repo. Only `specs/*.md` files and `ROADMAP.md`. The Phase 2b probe lives outside the repo and is deleted.
- Never write an external fact (version, package, command, flag, configuration key, tool behavior) that was not executed in Phase 2b. Never leave a version or a tool choice to the implementer ("latest", "current", "at implementation time").
- Never write a file before the user approves the breakdown in Phase 3.
- Never assume a decision the user did not confirm. Ask in Phase 2.
- Never reopen a decision recorded as closed in an ADR or an Implemented spec. If it must change, propose a new ADR.
- Never change a spec's status to Approved.
- If the user wants to skip Phase 2, remind them that the implementer cannot decide anything, so a vague spec blocks implementation later. If they insist, record "Definición rápida sin aclaración detallada" (in the spec's language) in the Decisions section of every spec.
