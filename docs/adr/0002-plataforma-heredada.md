# 0002. Plataforma heredada y modos Standalone / Integrated

- **Estado:** Propuesto
- **Fecha:** 2026-12-09

## Contexto

Se quiere heredar reglas comunes (auth, tenants, permisos, menú, respuesta, errores, logs) y centrarse solo en negocio. También se quiere poder desarrollar y probar un módulo sin el proveedor de identidad, sin colector de logs y sin otros servicios levantados.

## Decisión

- Lo transversal vive en `platform/` como bloques reutilizables:
  - `Platform.Abstractions`: `ICurrentUser`, `ITenantContext`, `IPermissionChecker`, `IClock`, `Result<T>`, `Error`.
  - `Platform.Web`: autenticación, autorización por permiso, envelope de respuesta, ProblemDetails, manejo global de excepciones, registro de menú.
  - `Platform.Data`: base de `DbContext`, filtro global por tenant, auditoría, convenciones de nombres snake_case.
  - `Platform.Messaging`: eventos de integración, outbox e inbox.
  - `Platform.Observability`: OpenTelemetry y logging.
  - `Platform.Testing`: fixtures de test reutilizables por cualquier módulo (ADR 0018).
- Un servicio hereda todo con `builder.AddPlatform()` y `app.UsePlatform()`.
- Al inicio la plataforma vive en el mismo repositorio. Cuando exista un segundo servicio o repositorio, se publica como paquetes NuGet versionados (`Ecommerce.Platform.*`) en un feed privado (GitHub Packages o similar). Nunca se copia código de plataforma entre repositorios.
- Los módulos solo dependen de `Platform.Abstractions` y de los métodos de extensión. Nunca leen `HttpContext.User`, claims ni headers directamente.
- Dos modos, por configuración `Platform:Mode`:
  - **Standalone** (desarrollo y tests): un `DevAuthHandler` crea el usuario a partir de `appsettings.Development.json` (userId, tenantId, roles). Los permisos se resuelven igual que en Integrated, a partir de esos roles. Logs solo a consola. Sin Keycloak.
  - **Integrated**: JWT real emitido por Keycloak, exportador OTLP activo.
- El modo Standalone queda bloqueado en `Production`: si `ASPNETCORE_ENVIRONMENT=Production` y `Mode=Standalone`, el Host no arranca.

## Alternativas consideradas

- **Plataforma copiada en cada servicio (template).** Genera divergencia entre servicios. Rechazado.
- **Plataforma como servicio remoto llamado en cada request.** Agrega latencia y un punto único de falla. Solo se usa para datos que cambian poco y se cachean (menú, configuración del tenant).

## Consecuencias

- Positivo: un módulo se levanta con `dotnet run` y PostgreSQL. Nada más.
- Positivo: los tests de integración no necesitan Keycloak.
- Negativo: la plataforma es un contrato. Romperla obliga a versionar (SemVer) y a migrar servicios.
- Riesgo: que la plataforma acumule lógica de negocio. Regla: si un concepto pertenece a un solo dominio, va en el módulo.

## Camino de escalamiento

Al separar microservicios, cada servicio referencia los paquetes NuGet de plataforma con la misma versión mayor.
