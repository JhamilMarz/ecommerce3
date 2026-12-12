# CLAUDE.md

Guidance for Claude Code in this repo. Always start with /caveman full.
This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## State

Ecommerce3. Planning phase: no product code yet. Do not write product code until the ADRs it depends on are `Aceptado` and an Approved spec exists.

Stack (see `docs/adr/`): .NET 10 modular monolith ready to split into services, PostgreSQL (schema per module), Keycloak (OIDC, tenant = Organization, one tenant per staff user), logical tenant isolation, no broker or Redis yet (outbox in PostgreSQL, HybridCache), Docker Compose, GitHub Actions (public repo, all rights reserved). Frontends through a BFF; images in Cloudflare R2, videos in a separate `Media` service on SeaweedFS, both through the S3 API. No payment gateway, no e-invoicing. Operates in the Americas and Europe: GDPR is the privacy baseline (ADR 0027). First module: throwaway walking skeleton `Products` (ADR 0013).

## Document map

Read only what the task needs.

| Need | Read |
|------|------|
| Why a decision was made | `docs/adr/README.md`, then the ADR |
| Folder layout, names, endpoint and handler patterns | `docs/platform/conventions.md` |
| Auth, Keycloak claims, tenants, permissions, menu, Standalone mode | `docs/platform/identity-tenancy.md` |
| Response shape, ProblemDetails, platform error codes | `docs/platform/api-contract.md` |
| How and where to test, risk classes, coverage | `docs/platform/testing.md` |
| A module's schema, permissions, menu, endpoints, error codes, events | `modules/<Module>/MODULE.md` |
| Order of work and open gaps | `ROADMAP.md` |

There is no global schema file and no global error-code file: each module documents its own in `MODULE.md`.

## Language

- Code, identifiers, commit messages, PR titles: English.
- ADRs, specs, `MODULE.md`, `docs/platform/*`, `ROADMAP.md`: Spanish.
- Spec status words: `Borrador`, `En revisión`, `Aprobado`, `Implementado`, `Obsoleto`.
- Spec header labels stay in English (`Status`, `Depends on`, `Part of`, `Date`, `Audited`, `Objective`, `ADR`, `Context`): the scripts parse them. Values and body in Spanish.

## Layout

```
platform/src/Ecommerce.Platform.<Part>/    platform/tests/
modules/<Module>/MODULE.md
modules/<Module>/src/Ecommerce.<Module>.{Contracts,Core,Api}/
modules/<Module>/tests/Ecommerce.<Module>.Tests/
modules/<Module>/db/NNN__slug.sql
host/Ecommerce.Host/  host/Ecommerce.Host.Media/   bff/Ecommerce.Bff.<Name>/
tests/ (Architecture, Host smoke, IdP)
docker/   scripts/   docs/   specs/
Ecommerce.slnx  Directory.Build.props  Directory.Packages.props
```

## Commands

- Build: `scripts/build.sh`
- Test (Docker required): `scripts/test.sh`; one test: `scripts/test.sh <test name>`
- Build and test run only through these two wrappers. Exit code 0 means green; the output is already filtered. Nothing else (pipeline, agents, CI, docs) may call the build or test tool directly. The first spec that creates the solution creates both wrappers, with the exact invocation verified in `/spec-plan`. Until then they do not exist.
- Rules check: `scripts/verify-rules.sh [base]`
- Spec checks: `scripts/spec-lint.sh NN[-MM]`, `scripts/spec-refs.sh NN`
- Local infra: `docker compose up -d` (PostgreSQL only, Standalone mode); `--profile idp` adds Keycloak.

## Hard rules

Each rule is checked by `scripts/verify-rules.sh` (marked [script]), by `tests/Ecommerce.Architecture.Tests` ([arch]), or by the spec-verifier ([review]).

### Module boundaries
1. A module project references only `platform/*` projects and other modules' `Ecommerce.<Other>.Contracts`. Never another module's `Core` or `Api`. [script] [arch]
2. Everything a module owns lives under `modules/<Module>/`. The Host registers a module only with `AddModule<TModule>()`. [review]
3. A module's SQL touches only its own schema. No foreign keys, joins, or views across module schemas. [review]
4. Cross-module calls go through `Contracts` interfaces or integration events published with `IEventPublisher` (outbox). Event consumers are idempotent. [review]

### Data
5. Schema change = a new `modules/<Module>/db/NNN__slug.sql` (next number in that module) plus the `MODULE.md` data section, in the same step. Never edit a script that is already on `main`. [script]
6. Tenant-scoped tables have `tenant_id uuid not null`, and their entities implement `ITenantScoped`. Indexes on them start with `tenant_id`. [review]

### API
7. Endpoint lambdas take the request DTO with `[FromBody]`. [script]
8. Every endpoint has `.WithName(...)`, `.WithSummary(...)`, and either `.RequirePermission(...)` or an explicit `.AllowAnonymous()`. [script]
9. Module endpoints never receive a tenant id (route, query, body, or header). The tenant comes only from `ITenantContext`. [script]
10. Handlers return `Result<T>`. Never `Results.*` or `IResult` from a handler, and never exceptions for expected failures. [script]
11. Error codes are `<Module>.<Name>` (platform: `Platform.<Name>`). Every new code is documented in the module's `MODULE.md` (platform codes in `docs/platform/api-contract.md`). [script]

### Runtime
12. Modules never read `HttpContext.User`, claims, or auth headers. Use `ICurrentUser`, `ITenantContext`, `IPermissionChecker`. [script]
13. Stateless: no static mutable state, no in-memory data needed for correctness. Cache only through the platform HybridCache helper (keys include the tenant). [script] [review]
14. Never log or return secrets, tokens, passwords, or full personal data. [review]
15. Every module runs in Standalone mode (no Keycloak) and inside `Ecommerce.Host`. [review]

### Dependencies
16. NuGet versions only in `Directory.Packages.props`. A new package must be MIT, Apache 2.0, or BSD; anything else needs an ADR (ADR 0015). [review]

### Tests
17. Every endpoint has integration tests for: success, 400 (if it has input), 401, 403 (missing permission), 404 (if it takes an id), and tenant isolation. [review]
18. Acceptance criteria follow the risk classes of `docs/platform/testing.md`. Critical criteria assert the exact status code, error code, and database state. [review]
19. Never weaken, skip, or delete an existing test to get green. [review]

### Specs
20. Every external fact a spec names (SDK and tool versions, package ids and exact versions, commands and flags, config file keys, required project properties, tool output a script parses) was executed during `/spec-plan` and is recorded with its observed result in `## Verificación de herramientas`. Never from memory, never "latest at implementation time". A fact the planner could not execute is an open question, not a spec line. Checked by `scripts/spec-lint.sh` and `/spec-audit`.

## Tooling

- Process by change type (ADR 0014): docs, config, dependency bumps = direct PR, no spec; small bug = `/spec`; feature = `/spec-plan`; architecture = ADR first.
- Spec workflow: `/spec-plan "<capability>" | ADR NNNN[, NNNN] | grupo N` (several small specs; ADR decisions are closed) or `/spec` (one spec) write Draft specs in `specs/`. `/spec-audit NN` checks a Draft spec against the code. The user changes the status to `Aprobado`. `/spec-run NN` runs the implement-verify loop (max 3 rounds) and stops at approval. The user ships with `scripts/spec-ship-auto.sh NN`.
- Automated pipeline (ADR 0029): `scripts/spec_pipeline_serie.py run NN-MM` implements several Approved specs in series (preflight, auto-audit, implementer, gate, verifier, ship) and parks the ones that need a decision in `.pipeline/pending.md`; `answer NN "..."` and `resume` continue. Agent `spec-auditor` is the non-interactive `/spec-audit` it uses.
- Agents in `.claude/agents/`: `spec-auditor` (pipeline only), `spec-implementer` (sonnet; implements one Approved spec literally on branch `spec-NN-slug`, never commits, reports GAP on ambiguity) and `spec-verifier` (read-only audit; APPROVED or REJECTED).
- `spec` and `spec-impl` are pinned upstream skills (`skills-lock.json`, `Klerith/fernando-skills`). They are generic; do not edit them. `spec-plan`, `spec-audit`, `spec-run` and the agents are local and follow this file.
- Scripts: `spec-report.sh` (run reports in `specs/reports/`), `spec-lint.sh` (spec shape: size, determinism, criteria tags), `spec-refs.sh` (spec vs code; names declared in `## Nombres nuevos`), `spec-snapshot.sh`, `spec-status.sh`, `spec-pr.sh`, `spec-ship-auto.sh`, `spec-usage.sh`, `verify-rules.sh`.
