# SPEC 02 — Platform.Web, Host y health checks

> **Status:** Aprobado
> **Depends on:** SPEC 01
> **Part of:** Esqueleto (SPEC 01–05)
> **Date:** 2026-12-10
> **Objective:** Crear `Ecommerce.Platform.Web` (`AddModule<T>`, `MapModules`, health), el `Ecommerce.Host` que lo compone y tests de humo en proceso de `/health/live` y `/health/ready`.
> **ADR:** 0001, 0012, 0016
> **Context:** `docs/platform/conventions.md`

## Por qué

El Host debe registrar módulos solo con `AddModule<T>()` (regla 2). Esa extensión vive en `Platform.Web` y no en el Host, para que el `DevHost` de la plantilla de módulos (ADR 0016) la reutilice. Decisiones comunes del esqueleto: ver SPEC 01.

## Alcance

**Dentro:**

- Proyecto `platform/src/Ecommerce.Platform.Web` con `AddModule<TModule>()`, `MapModules()`, `AddPlatformHealth()` y `MapHealth()`.
- Proyecto `host/Ecommerce.Host` (`Program.cs`, `appsettings.json`).
- Proyecto `tests/Ecommerce.Host.SmokeTests` (en proceso, con `WebApplicationFactory`).
- Tests de `AddModule`/`MapModules` en `platform/tests/Ecommerce.Platform.Tests`.

**Fuera:**

- `AddPlatform()`/`UsePlatform()`, ProblemDetails, envelope: grupo 2.
- Modo Standalone, autenticación, bloqueo en Production: grupo 4.
- Check de PostgreSQL en `/health/ready`: grupo 3.
- Dockerfile, smoke con imagen y compose: grupo 10.
- Observabilidad (OpenTelemetry): grupo 10.

## Modelo de datos

No hay datos persistentes. API pública nueva en `Ecommerce.Platform.Web`:

```csharp
namespace Ecommerce.Platform.Web.Modules;
public static class ModuleRegistration
{
    public static WebApplicationBuilder AddModule<TModule>(this WebApplicationBuilder builder)
        where TModule : IModule, new();
    public static WebApplication MapModules(this WebApplication app);
}

namespace Ecommerce.Platform.Web.Health;
public static class HealthRegistration
{
    public static IServiceCollection AddPlatformHealth(this IServiceCollection services);
    public static IEndpointRouteBuilder MapHealth(this IEndpointRouteBuilder endpoints);
}
```

Comportamiento:

- `AddModule<TModule>()` crea `new TModule()`, llama `AddServices(builder.Services, builder.Configuration)` y registra la instancia como singleton de `IModule` (`services.AddSingleton<IModule>(instance)`). No hay estado estático (regla 13).
- Si ya hay un `IModule` registrado del mismo tipo `TModule`, lanza `InvalidOperationException`. Si ya hay uno con el mismo `Schema.Name`, lanza `InvalidOperationException`.
- `MapModules()` resuelve `IEnumerable<IModule>` de `app.Services` y llama `MapEndpoints(app)` de cada uno, en orden de registro.
- `AddPlatformHealth()` llama `services.AddHealthChecks()`.
- `MapHealth()` mapea `GET /health/live` (`Predicate = _ => false`, siempre sano) y `GET /health/ready` (`Predicate = c => c.Tags.Contains("ready")`; sin checks registrados, sano). Ambos responden `200` con cuerpo de texto `Healthy`, con `.WithName("HealthLive")` / `.WithName("HealthReady")`, `.WithSummary(...)` y `.AllowAnonymous()`.

## Nombres nuevos

- Crea: `platform/src/Ecommerce.Platform.Web/Ecommerce.Platform.Web.csproj`, `Ecommerce.Platform.Web`, `Platform.Web`, `Modules/ModuleRegistration.cs`, `Health/HealthRegistration.cs`, `MapModules`, `MapHealth`, `AddPlatformHealth`, `platform/tests/Ecommerce.Platform.Tests/Modules/ModuleRegistrationTests.cs`, `platform/tests/Ecommerce.Platform.Tests/Health/HealthRegistrationTests.cs`, `ModuleRegistrationTests.cs`, `HealthRegistrationTests.cs`, `FakeModule`, `OtherFakeModule`, `FakeMarker`, `AddModule_registers_module_services`, `MapModules_maps_module_endpoints`, `AddModule_twice_with_same_module_throws`, `AddModule_with_duplicated_schema_throws`, `Ready_with_failing_check_returns_503`, `host/Ecommerce.Host/Ecommerce.Host.csproj`, `Program.cs`, `appsettings.json`, `tests/Ecommerce.Host.SmokeTests/Ecommerce.Host.SmokeTests.csproj`, `tests/Ecommerce.Host.SmokeTests/HealthSmokeTests.cs`, `Ecommerce.Host.SmokeTests`, `HealthSmokeTests.cs`.
- Externos (framework, o fuera de esta spec; no se crean aquí): `FrameworkReference`, `IEnumerable`, `InvalidOperationException`, `TestServer`, `WebApplicationFactory`, `Healthy`, `Information`, `ASPNETCORE_URLS`, `AddPlatform`, `UsePlatform`, `DevHost`, `launchSettings`, `launchSettings.json`, `appsettings.Development.json`, `services.AddHealthChecks`, `app.Run`, `app.Services`.

## Plan de implementación

1. **Platform.Web y módulos.** Crear `platform/src/Ecommerce.Platform.Web/Ecommerce.Platform.Web.csproj` (`FrameworkReference` `Microsoft.AspNetCore.App`, referencia a Abstractions) y `Modules/ModuleRegistration.cs`. Agregar a `Ecommerce.slnx`. Agregar `Microsoft.AspNetCore.TestHost` a `Directory.Packages.props` (última estable, MIT). En `Ecommerce.Platform.Tests` agregar referencia a Platform.Web y `Modules/ModuleRegistrationTests.cs` con un `FakeModule` (schema `fake`, servicio marcador `FakeMarker`, `GET /fake` devuelve `ok`, con `.WithName`, `.WithSummary`, `.AllowAnonymous`) y un `OtherFakeModule` con el mismo schema.
2. **Health.** Crear `Health/HealthRegistration.cs` en Platform.Web. En `Ecommerce.Platform.Tests` agregar `Health/HealthRegistrationTests.cs` con `TestServer`.
3. **Host.** Crear `host/Ecommerce.Host/Ecommerce.Host.csproj` (`Microsoft.NET.Sdk.Web`, referencia a Platform.Web), `Program.cs` y `appsettings.json`. `Program.cs`: `WebApplication.CreateBuilder(args)`, `builder.Services.AddPlatformHealth()`, un comentario `// Módulos: builder.AddModule<TModule>();`, `var app = builder.Build()`, `app.MapHealth()`, `app.MapModules()`, `app.Run()`, y `public partial class Program;` al final. `appsettings.json` solo con `Logging:LogLevel:Default` `Information`. Sin lógica de negocio. Agregar a `Ecommerce.slnx` en carpeta `/host/`. En `docs/platform/conventions.md` anotar la composición del Host.
4. **Smoke.** Crear `tests/Ecommerce.Host.SmokeTests/Ecommerce.Host.SmokeTests.csproj` (referencia a `Ecommerce.Host`, paquete `Microsoft.AspNetCore.Mvc.Testing` en `Directory.Packages.props`, última estable, MIT) y `HealthSmokeTests.cs` con `WebApplicationFactory<Program>`. Agregar a `Ecommerce.slnx`.

## Criterios de aceptación

- [ ] [normal] Build sin warnings, tests y `dotnet format --verify-no-changes` pasan — [manual: comandos del CLAUDE.md]
- [ ] [alto] `AddModule<FakeModule>()` registra los servicios del módulo (resolver `FakeMarker` funciona) — [test] `platform/tests/Ecommerce.Platform.Tests/Modules/ModuleRegistrationTests.cs` (`AddModule_registers_module_services`)
- [ ] [alto] Tras `MapModules()`, `GET /fake` responde `200` con `ok` — [test] `ModuleRegistrationTests.cs` (`MapModules_maps_module_endpoints`)
- [ ] [alto] `AddModule<FakeModule>()` dos veces lanza `InvalidOperationException` — [test] `ModuleRegistrationTests.cs` (`AddModule_twice_with_same_module_throws`)
- [ ] [alto] `AddModule<FakeModule>()` y `AddModule<OtherFakeModule>()` (mismo schema) lanza `InvalidOperationException` — [test] `ModuleRegistrationTests.cs` (`AddModule_with_duplicated_schema_throws`)
- [ ] [alto] `GET /health/live` y `GET /health/ready` responden `200` y `Healthy` con `MapHealth()` — [test] `platform/tests/Ecommerce.Platform.Tests/Health/HealthRegistrationTests.cs`
- [ ] [alto] `/health/ready` responde `503` si se registra un check con tag `ready` que falla; `/health/live` sigue en `200` — [test] `HealthRegistrationTests.cs` (`Ready_with_failing_check_returns_503`)
- [ ] [normal] El Host real responde `200` en `/health/live` y `/health/ready` y `404` en `/ruta-inexistente` — [test] `tests/Ecommerce.Host.SmokeTests/HealthSmokeTests.cs`
- [ ] [normal] `Program.cs` no contiene lógica de negocio ni lee `HttpContext.User` — [manual: lectura]
- [ ] [normal] `docs/platform/conventions.md` documenta la composición del Host y `AddModule` — [manual: lectura]
- [ ] [normal] `scripts/verify-rules.sh` no reporta FAIL — [manual: comando]

## Decisiones

- **Sí:** `AddModule<T>` y `MapModules` en `Platform.Web` — cerrada por ADR 0016 (el Host solo registra con `AddModule<TModule>()`).
- **Sí:** `/health/live` y `/health/ready` — cerrada por ADR 0012.
- **Sí:** `/health/ready` sin checks por ahora (siempre `200`); el grupo 3 agrega PostgreSQL con tag `ready`. Motivo: no hay código de datos todavía.
- **Sí:** el registro de módulos es un `IModule` singleton en DI, sin estática. Motivo: regla 13 (sin estado estático mutable).
- **Sí:** `new()` como restricción de `AddModule`. Motivo: el módulo declara sus servicios en `AddServices`; no recibe dependencias en el constructor.
- **Sí:** health anónimo. Motivo: compose y Kubernetes lo consultan sin credenciales.
- **No:** `AddPlatform()` ahora. Motivo: agrupa piezas de grupos 2 y 4; se crea cuando haya qué agrupar.
- **No:** `launchSettings.json`. Motivo: `appsettings.Development.json` y `launchSettings` son locales; la URL se fija con `ASPNETCORE_URLS`.

## Qué no está en esta spec

- Autenticación, tenant, permisos, menú.
- ProblemDetails y envelope de respuesta.
- Check de base de datos.
- Imagen Docker, OpenTelemetry.
- Ningún módulo real (`Products` es el grupo 6).
