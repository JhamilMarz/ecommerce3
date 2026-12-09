# 0019. CI/CD con GitHub Actions

- **Estado:** Propuesto
- **Fecha:** 2026-12-09

## Decisión

### Workflows

| Workflow | Disparo | Pasos |
|----------|---------|-------|
| `ci.yml` | PR y push a `main` | restore con caché NuGet, `dotnet format --verify-no-changes`, build con warnings como errores, tests unit + integración + arquitectura (Testcontainers funciona en `ubuntu-latest`), `scripts/verify-rules.sh`, reporte de cobertura |
| `security.yml` | PR y semanal | `dotnet list package --vulnerable`, verificación de licencias NuGet (lista permitida, ADR 0015), gitleaks (secretos), Trivy (imagen y dependencias) |
| `codeql.yml` | PR, push a `main` y semanal | CodeQL para C# y GitHub Actions (gratis en repositorio público) |
| `image.yml` | push a `main` y tags | build de imagen, smoke test con compose, push a GHCR con tag SHA y semver |
| `nightly.yml` | cron diario | tests con Keycloak real, smoke completo |

- Dependabot para NuGet, imágenes Docker y GitHub Actions.
- Acciones fijadas por SHA, no por tag.
- Filtros por ruta: cambios en `modules/<M>/` corren tests de ese módulo + arquitectura + smoke. Cambios en `platform/` corren todo.

### Ramas y PR

- `main` protegida: PR obligatorio, checks `ci` y `security` en verde.
- Una spec = una rama `spec-NN-slug` = un PR (flujo `/spec-run`).
- Conventional Commits (`feat:`, `fix:`, `docs:`).

### CD

- Hoy: imagen en GHCR, despliegue manual (`docker compose pull && up`) en el servidor.
- Después: workflow de despliegue con environments de GitHub (staging con aprobación a producción), y Helm en Kubernetes.

## Consecuencias

- **Repositorio público, plan gratuito** (decidido): minutos ilimitados en runners estándar de GitHub, CodeQL, secret scanning con push protection y Dependabot gratis.
- Límites del plan gratuito: 20 jobs concurrentes, 6 h por job. Suficiente.
- Seguridad por ser público:
  - Activar secret scanning y push protection.
  - Nunca secretos reales en el repositorio. El realm de Keycloak versionado solo tiene usuarios y contraseñas de desarrollo.
  - Workflows con `permissions:` mínimos; `pull_request` (no `pull_request_target`) para PRs de forks, que no reciben secretos.
  - Exigir aprobación para workflows de contribuidores externos.
