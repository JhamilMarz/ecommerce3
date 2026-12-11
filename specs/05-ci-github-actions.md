# SPEC 05 — Workflow `ci` y Dependabot

> **Status:** Borrador
> **Depends on:** SPEC 01, SPEC 02, SPEC 03
> **Part of:** Esqueleto (SPEC 01–05)
> **Date:** 2026-12-10
> **Objective:** Crear `.github/workflows/ci.yml` (format, build, tests, verify-rules, cobertura) y `.github/dependabot.yml`.
> **ADR:** 0019
> **Context:** `docs/platform/testing.md`

## Por qué

`main` protegida exige el check `ci` en verde (ADR 0019). Decisiones comunes del esqueleto: ver SPEC 01. Los workflows `security`, `codeql`, `image` y `nightly` pertenecen al grupo 10.

## Alcance

**Dentro:**

- `.github/workflows/ci.yml` con un solo job llamado `ci`.
- `.config/dotnet-tools.json` con ReportGenerator.
- `.github/dependabot.yml` para `nuget`, `docker-compose`, `github-actions` y `dotnet-sdk`.

**Fuera:**

- `security.yml`, `codeql.yml`, `image.yml`, `nightly.yml`: grupo 10.
- Umbrales de cobertura que bloquean el PR: se confirman tras el grupo 6 (ADR 0018).
- Filtros por ruta de módulo: se difieren; con pocos proyectos corre todo.
- Dependabot para `docker` (Dockerfile): grupo 10, cuando exista el Dockerfile.
- Protección de rama y secret scanning: configuración manual en GitHub.

## Modelo de datos

No hay datos. Contenido de `ci.yml`:

- `name: ci`. Disparo: `pull_request` (a `main`) y `push` a `main`.
- `permissions: contents: read`.
- `concurrency`: grupo `ci-${{ github.ref }}`, `cancel-in-progress: true`.
- Job `ci` (`name: ci`), `runs-on: ubuntu-latest`, `timeout-minutes: 20`.

Pasos del job, en orden:

1. `actions/checkout` con `fetch-depth: 0`.
2. `actions/setup-dotnet` con `global-json-file: global.json`, `cache: true`, `cache-dependency-path: Directory.Packages.props`.
3. `dotnet restore Ecommerce.slnx`.
4. `dotnet format Ecommerce.slnx --verify-no-changes --no-restore`.
5. `dotnet build Ecommerce.slnx --no-restore -c Release -warnaserror`.
6. `dotnet test Ecommerce.slnx --no-build -c Release --collect:"XPlat Code Coverage" --results-directory coverage`.
7. `scripts/verify-rules.sh origin/${{ github.base_ref }}`, solo si `github.event_name == 'pull_request'`.
8. `dotnet tool restore`, luego `dotnet reportgenerator -reports:"coverage/**/coverage.cobertura.xml" -targetdir:coverage-report -reporttypes:MarkdownSummaryGithub`, y `cat coverage-report/SummaryGithub.md >> "$GITHUB_STEP_SUMMARY"`. Corre con `if: always()`.

Las acciones se fijan por SHA de commit con el tag en un comentario (`uses: actions/checkout@<sha40> # v4.x.y`). El implementador usa la última versión estable de cada acción y obtiene el SHA con `git ls-remote https://github.com/<owner>/<repo> 'refs/tags/<tag>*'` (el commit apuntado por el tag, forma `^{}` si es un tag anotado).

`.github/dependabot.yml`: `version: 2`; cuatro entradas con `schedule.interval: weekly`, `day: monday`, `open-pull-requests-limit: 5`, `commit-message.prefix: "chore"`:

| `package-ecosystem` | `directory` |
|---------------------|-------------|
| `nuget` | `/` |
| `docker-compose` | `/` |
| `github-actions` | `/` |
| `dotnet-sdk` | `/` |

## Nombres nuevos

- Crea: `.config/dotnet-tools.json`, `.github/workflows/ci.yml`, `ci.yml`, `.github/dependabot.yml`, `dependabot.yml`, `coverage-report/SummaryGithub.md`.
- Externos (framework, o fuera de esta spec; no se crean aquí): `actions/checkout`, `actions/setup-dotnet`, `setup-dotnet`, `global-json-file`, `dotnet-reportgenerator-globaltool`, `dotnet-sdk`, `github-actions`, `package-ecosystem`, `pull_request`, `pull_request_target`, `security.yml`, `codeql.yml`, `image.yml`, `nightly.yml`.

## Plan de implementación

1. **Herramienta de cobertura.** Crear `.config/dotnet-tools.json` (manifiesto, `version: 1`, `isRoot: true`) con `dotnet-reportgenerator-globaltool` en su última versión estable (Apache 2.0). `dotnet tool restore` funciona.
2. **Workflow.** Crear `.github/workflows/ci.yml` con la estructura anterior. Validar el YAML con `python3 -c "import yaml,sys; yaml.safe_load(open('.github/workflows/ci.yml'))"`. Ejecutar localmente los pasos 3 a 6 y 8 para confirmar que los comandos funcionan.
3. **Dependabot.** Crear `.github/dependabot.yml` con las cuatro entradas. Validar el YAML igual que arriba.

## Criterios de aceptación

- [ ] [normal] `ci.yml` y `dependabot.yml` son YAML válido — [manual: comando de validación del paso 2]
- [ ] [alto] Toda línea `uses:` de `ci.yml` termina en un SHA de 40 hex y un comentario con el tag — [cmd] `! grep -E 'uses:' .github/workflows/ci.yml | grep -vE '@[0-9a-f]{40} # '`
- [ ] [alto] `ci.yml` declara `permissions: contents: read` y no usa `pull_request_target` — [cmd] `grep -A1 -E '^permissions:' .github/workflows/ci.yml | grep -q 'contents: read' && ! grep -q pull_request_target .github/workflows/ci.yml`
- [ ] [normal] El job se llama `ci` — [manual: lectura]
- [ ] [normal] En local, restore, format, build `-warnaserror`, test con cobertura y reportgenerator terminan sin error — [manual: comandos del paso 2]
- [ ] [normal] `coverage-report/SummaryGithub.md` se genera — [manual: comprobar el archivo tras el paso anterior]
- [ ] [normal] `dependabot.yml` cubre `nuget`, `docker-compose`, `github-actions`, `dotnet-sdk` — [manual: lectura]
- [ ] [normal] El PR de esta spec muestra el check `ci` en verde en GitHub — [n/a: lo exige `scripts/spec-ship-auto.sh`, que no hace merge sin CI verde]
- [ ] [normal] Configurar en GitHub la protección de `main` (PR obligatorio, check `ci` requerido) y activar secret scanning con push protection — [manual: ajustes del repositorio, lo hace el usuario]
- [ ] [normal] `scripts/verify-rules.sh` no reporta FAIL — [manual: comando]

## Decisiones

- **Sí:** pasos de `ci.yml` según la tabla de ADR 0019 — cerrada por ADR 0019.
- **Sí:** acciones por SHA, `permissions` mínimos, `pull_request` y no `pull_request_target` — cerrada por ADR 0019.
- **Sí:** Dependabot para NuGet, imágenes Docker y GitHub Actions — cerrada por ADR 0019. Imágenes Docker = ecosistema `docker-compose` hoy; `docker` se agrega con el Dockerfile.
- **Sí:** `dotnet-sdk` en Dependabot. Motivo: mantiene `global.json` al día.
- **Sí:** `verify-rules.sh` solo en `pull_request`. Motivo: necesita rama base; `main` está protegida, así que todo push llega por PR.
- **Sí:** cobertura solo como reporte en el summary, sin umbral. Motivo: ADR 0018 confirma umbrales tras el grupo 6.
- **Sí:** el check requerido en `main` es solo `ci` por ahora. Motivo: `security` no existe hasta el grupo 10; agregarlo entonces.
- **No:** filtros por ruta. Motivo: ADR 0019 los prevé, pero con una plataforma pequeña no ahorran tiempo; se reevalúa en el grupo 10.
- **No:** subir artefactos de cobertura. Motivo: el summary basta.
- **No:** matriz de sistemas operativos. Motivo: se despliega en Linux.

## Riesgos

| Riesgo | Mitigación |
|--------|------------|
| Los SHA de acciones quedan obsoletos | Dependabot `github-actions` los actualiza |
| El SDK 10 aún no está en `setup-dotnet` con la versión de `global.json` | `rollForward: latestFeature` y `global-json-file`; si falla, el implementador reporta GAP |
| `dotnet format` distinto entre local y CI | Mismo SDK por `global.json` |

## Qué no está en esta spec

- Workflows `security`, `codeql`, `image`, `nightly`.
- Despliegue (CD).
- Umbrales de cobertura bloqueantes.
- Cambios en `scripts/verify-rules.sh`.
