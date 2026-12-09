# CLAUDE.md

Guidance for Claude Code in this repo. Always start with /caveman full.
This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## State

Early-stage repo ("Ecommerce3" per README). Planning phase: no source code yet; do not write code until the architecture ADRs are accepted. Architecture decisions live in `docs/adr/` (index in `docs/adr/README.md`): .NET 10 modular monolith, PostgreSQL, Keycloak (OIDC, multitenant via Organizations; proposed, replaced Zitadel over AGPL), logical tenant isolation, no broker/Redis yet. First module is the throwaway walking skeleton `Products` (ADR 0013).

## Tooling

- `.claude/skills/` and `.agents/skills/` hold installed agent skills. `spec` and `spec-impl` are pinned in `skills-lock.json` (source: `Klerith/fernando-skills`). `.claude/skills/` also has `spec-plan`, `spec-audit`, `spec-run` (not in the lock file). Spec-driven workflow: `/spec-plan` or `/spec` writes specs in `specs/`, `/spec-audit` checks a Draft spec against code, `/spec-run NN` runs implement-verify loop (max 3 rounds) and stops at approval; user ships.
- `.claude/agents/`: `spec-implementer` (sonnet; implements one Approved spec literally on branch `spec-NN-slug`, never commits, reports GAP when spec is ambiguous) and `spec-verifier` (opus; read-only audit, returns APPROVED or REJECTED).
- `.claude/skills/settings.json`: allows `dotnet build *` and `git checkout *`.
- `specs/reports/`: implementer/verifier reports written per spec run.
- `scripts/verify-rules.sh [base]`: heuristic check of hard rules on branch changes vs `main` (FAIL/WARN, exit 1 on FAIL). Assumes a planned .NET layout not yet present: `src/Modules/<Module>`, `tests/`, `Notes/Scripts/NNN__*.sql`, `ContextBD.md`, `Notes/ApiI18nContract.md`. Rules: module independence, endpoints (`[FromBody]`, `WithName`/`WithSummary`, tenant check), handlers no raw `Results.*`, handlers registered in DI, no static mutable state, schema scripts sequential, error codes documented.
- Gaps: spec skills and agents call `scripts/spec-report.sh`, `spec-refs.sh`, `spec-snapshot.sh`, `spec-ship-auto.sh`; these do not exist yet. Hard-rules section in this file not written yet (agents expect it).
