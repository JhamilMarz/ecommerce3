# SPEC 01 — Base del repositorio y Platform.Abstractions

> **Status:** Borrador
> **Depends on:** ninguno
> **Part of:** Esqueleto (SPEC 01–05)
> **Date:** 2026-12-10
> **Objective:** Crear la solución `Ecommerce.slnx` con las propiedades de build compartidas, el proyecto `Ecommerce.Platform.Abstractions` (contrato `IModule`) y el proyecto de tests de plataforma.
> **ADR:** 0001, 0015, 0016
> **Context:** `docs/platform/conventions.md`, `docs/platform/testing.md`

## Por qué

Es la primera spec de código. Fija las decisiones comunes del esqueleto (versión de .NET, nullable, warnings como errores, versiones centralizadas, librerías de test). Las demás specs del grupo 1 las referencian en lugar de repetirlas.

## Alcance

**Dentro:**

- `global.json`, `Directory.Build.props`, `Directory.Packages.props`, `.editorconfig`, `Ecommerce.slnx`.
- Proyecto `platform/src/Ecommerce.Platform.Abstractions` con `IModule` y `ModuleSchema`.
- Proyecto `platform/tests/Ecommerce.Platform.Tests` con xUnit v3 y los tests de `ModuleSchema`.
- Actualizar `docs/platform/conventions.md` con el contrato de `IModule`.

**Fuera (otras specs):**

- `AddModule<T>`, `MapModules`, health, Host: SPEC 02.
- Tests de arquitectura: SPEC 03.
- `docker-compose.yml`: SPEC 04.
- `ci.yml` y Dependabot: SPEC 05.
- `Permissions` y `Menu` en `IModule`: grupo 5 (ADR 0005, 0006, 0028).
- Carpeta de scripts SQL en `ModuleSchema`: grupo 3 (DbUp, ADR 0007).
- `Result<T>`, `Error`: grupo 2. `ICurrentUser`, `ITenantContext`, `IClock`: grupo 4.

## Modelo de datos

No hay datos persistentes. Tipos nuevos en `Ecommerce.Platform.Abstractions`:

```csharp
namespace Ecommerce.Platform.Abstractions.Modules;

public interface IModule
{
    ModuleSchema Schema { get; }
    void AddServices(IServiceCollection services, IConfiguration configuration);
    void MapEndpoints(IEndpointRouteBuilder endpoints);
}

public sealed record ModuleSchema
{
    public ModuleSchema(string name);   // lanza ArgumentException si no cumple ^[a-z][a-z0-9_]*$
    public string Name { get; }
}
```

`IServiceCollection` y `IConfiguration` vienen de `Microsoft.Extensions.*`; `IEndpointRouteBuilder` de `Microsoft.AspNetCore.Routing`. El proyecto declara `<FrameworkReference Include="Microsoft.AspNetCore.App" />`.

## Nombres nuevos

- Crea: `global.json`, `Directory.Build.props`, `Directory.Packages.props`, `.editorconfig`, `Ecommerce.slnx`, `platform/src/Ecommerce.Platform.Abstractions/Ecommerce.Platform.Abstractions.csproj`, `Ecommerce.Platform.Abstractions`, `Platform.Abstractions`, `Modules/IModule.cs`, `Modules/ModuleSchema.cs`, `IModule`, `IModule.MapEndpoints`, `AddServices`, `MapEndpoints`, `ModuleSchema`, `platform/tests/Ecommerce.Platform.Tests/Ecommerce.Platform.Tests.csproj`, `platform/tests/Ecommerce.Platform.Tests/Modules/ModuleSchemaTests.cs`, `ModuleSchemaTests.cs`, `Valid_name_is_kept`, `Same_name_is_equal`, `Invalid_name_throws`.
- Externos (framework, o fuera de esta spec; no se crean aquí): `IServiceCollection`, `IConfiguration`, `IEndpointRouteBuilder`, `ArgumentException`, `FrameworkReference`, `OutputType`, `Exe`, `TargetFramework`, `net10.0`, `Nullable`, `ImplicitUsings`, `TreatWarningsAsErrors`, `EnforceCodeStyleInBuild`, `InvariantGlobalization`, `ManagePackageVersionsCentrally`, `PackageVersion`, `rollForward`, `latestFeature`, `allowPrerelease`, `xunit.v3`, `xunit.runner.visualstudio`, `coverlet.collector`, `NSubstitute`, `Shouldly`, `docker-compose.yml`, `ci.yml`, `Permissions`, `Menu`, `IClock`, `MapModules`.

## Plan de implementación

1. **Archivos raíz.** Crear en la raíz del repositorio:
   - `global.json`: `sdk.version` `10.0.100`, `rollForward` `latestFeature`, `allowPrerelease` `false`.
   - `Directory.Build.props`: `TargetFramework` `net10.0`, `Nullable` `enable`, `ImplicitUsings` `enable`, `TreatWarningsAsErrors` `true`, `EnforceCodeStyleInBuild` `true`, `Deterministic` `true`, `InvariantGlobalization` `true`.
   - `Directory.Packages.props`: `ManagePackageVersionsCentrally` `true` y `PackageVersion` para `Microsoft.NET.Test.Sdk`, `xunit.v3`, `xunit.runner.visualstudio`, `Shouldly`, `NSubstitute`, `coverlet.collector`. Cada versión es la última estable (sin prerelease) disponible al implementar. Todas con licencia MIT, Apache 2.0 o BSD (ADR 0015).
   - `.editorconfig`: `root = true`, `charset = utf-8`, `end_of_line = lf`, `insert_final_newline = true`, indentación de 4 espacios en `*.cs`, 2 espacios en `*.{csproj,props,slnx,json,yml,yaml,md}`, `csharp_style_namespace_declarations = file_scoped:warning`, `dotnet_sort_system_directives_first = true`, `csharp_using_directive_placement = outside_namespace:warning`.
2. **Abstractions.** Crear `platform/src/Ecommerce.Platform.Abstractions/Ecommerce.Platform.Abstractions.csproj` (con la `FrameworkReference`), `Modules/IModule.cs` y `Modules/ModuleSchema.cs`. Crear `Ecommerce.slnx` con carpetas de solución `/platform/` y `/tests/`, y agregar el proyecto. `dotnet build Ecommerce.slnx` pasa sin warnings.
3. **Tests de plataforma.** Crear `platform/tests/Ecommerce.Platform.Tests/Ecommerce.Platform.Tests.csproj` (`OutputType` `Exe`, requisito de xUnit v3; referencia a Abstractions; paquetes de test y `coverlet.collector`) y `Modules/ModuleSchemaTests.cs`. Agregarlo a `Ecommerce.slnx`. `dotnet test` pasa.
4. **Documentación.** En `docs/platform/conventions.md` agregar la sección "Contrato de IModule" (miembros, regla del nombre de schema, qué se agrega en grupos 3 y 5) y en la estructura de `Platform.Abstractions` anotar que `IModule` ya existe. Ejecutar `scripts/verify-rules.sh` sin FAIL.

## Criterios de aceptación

- [ ] [normal] `dotnet build Ecommerce.slnx --nologo -v q` termina con 0 warnings y 0 errores — [manual: comando del CLAUDE.md]
- [ ] [normal] `dotnet test Ecommerce.slnx --nologo -v q` pasa — [manual: comando del CLAUDE.md]
- [ ] [normal] `dotnet format Ecommerce.slnx --verify-no-changes` pasa — [manual: comando]
- [ ] [alto] `new ModuleSchema("products")` y `new ModuleSchema("order_item")` tienen `Name` igual al texto recibido — [test] `platform/tests/Ecommerce.Platform.Tests/Modules/ModuleSchemaTests.cs` (`Valid_name_is_kept`)
- [ ] [alto] `new ModuleSchema(...)` con `""`, `null`, `"Products"`, `"1products"`, `"order-item"` y `"order item"` lanza `ArgumentException` — [test] `ModuleSchemaTests.cs` (`Invalid_name_throws`)
- [ ] [alto] Dos `ModuleSchema` con el mismo `Name` son iguales (igualdad de record) — [test] `ModuleSchemaTests.cs` (`Same_name_is_equal`)
- [ ] [normal] Ningún `.csproj` contiene `PackageReference` con atributo `Version` — [manual: `grep -r 'PackageReference.*Version=' --include=*.csproj .` sin resultados]
- [ ] [normal] Cada paquete de `Directory.Packages.props` tiene licencia MIT, Apache 2.0 o BSD — [manual: revisión en nuget.org]
- [ ] [normal] `docs/platform/conventions.md` documenta el contrato de `IModule` — [manual: lectura]
- [ ] [normal] `scripts/verify-rules.sh` no reporta FAIL — [manual: comando]

## Decisiones

- **Sí:** .NET 10 (`net10.0`) — cerrada por ADR 0001.
- **Sí:** Central Package Management en `Directory.Packages.props` — cerrada por ADR 0015.
- **Sí:** xUnit v3, Shouldly, NSubstitute, coverlet — cerrada por ADR 0018.
- **Sí:** `IModule` solo con `Schema`, `AddServices`, `MapEndpoints`. `Permissions` y `Menu` se agregan en el grupo 5. Motivo: sus tipos dependen de ADR 0005, 0006 y 0028; aún no hay módulos que se rompan.
- **Sí:** `ModuleSchema` solo con `Name`. La carpeta `db/` la decide la spec de DbUp del grupo 3. Motivo: cómo se empaquetan los scripts para correr fuera del repositorio es decisión de ADR 0007, no de este esqueleto.
- **Sí:** `Platform.Abstractions` usa `FrameworkReference` a `Microsoft.AspNetCore.App`. Motivo: `IEndpointRouteBuilder` vive ahí y `IModule.MapEndpoints` lo necesita; es parte del shared framework, sin paquetes extra.
- **Sí:** `TreatWarningsAsErrors` global. Motivo: ADR 0019 pide build con warnings como errores.
- **Sí:** `global.json` con `rollForward` `latestFeature`. Motivo: CI y desarrolladores pueden tener parches distintos del SDK 10.
- **No:** `Directory.Build.props` por carpeta. Motivo: un solo archivo raíz lo heredan también los módulos copiados (ADR 0016).
- **No:** FluentAssertions, Moq. Motivo: licencia (ADR 0015).

## Riesgos

| Riesgo | Mitigación |
|--------|------------|
| El SDK local es 8.0.134; no compila `net10.0` | Instalar SDK 10 antes de `/spec-run`. El implementador reporta GAP si `dotnet --version` no es 10.x |
| `xunit.v3` exige `OutputType` `Exe` | Está indicado en el paso 3 |

## Qué no está en esta spec

- Ningún endpoint, Host ni health (SPEC 02).
- Reglas de arquitectura (SPEC 03).
- Docker (SPEC 04) ni GitHub Actions (SPEC 05).
- `Permissions`, `Menu`, carpeta de scripts SQL en `IModule`/`ModuleSchema`.
