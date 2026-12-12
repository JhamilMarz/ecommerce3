# SPEC 03 — Tests de arquitectura

> **Status:** Aprobado
> **Depends on:** SPEC 01, SPEC 02
> **Part of:** Esqueleto (SPEC 01–05)
> **Date:** 2026-12-10
> **Objective:** Crear `Ecommerce.Architecture.Tests` con NetArchTest: reglas de límites entre módulos, de plataforma y de estado estático, descubiertas por convención de nombres.
> **ADR:** 0001, 0016, 0018
> **Context:** `docs/platform/testing.md`, `docs/platform/conventions.md`

## Por qué

Sin tests de arquitectura los límites se degradan (ADR 0001). Hoy no existe ningún módulo, así que las reglas de módulo pasan vacías; se prueban con tipos sintéticos. Cuando llegue `Products` (grupo 6) quedan activas sin tocar este proyecto. Decisiones comunes del esqueleto: ver SPEC 01.

## Alcance

**Dentro:**

- Proyecto `tests/Ecommerce.Architecture.Tests` con `NetArchTest.Rules`.
- Descubrimiento de ensamblados `Ecommerce.<Módulo>.{Contracts,Core,Api}` por convención.
- Reglas: dependencias entre módulos (reglas 1 y 2 del CLAUDE.md), `Core` no depende de `Api`, `Contracts` no depende de `Core` ni `Api`, plataforma independiente de módulos y del Host, Host sin dependencia de `Core`, sin estado estático mutable (regla 13).
- Tipos sintéticos en `Fixtures/` para probar las reglas.

**Fuera:**

- Regla de tenant y permisos sobre endpoints: son `[script]`/`[review]` y viven en grupos 4 y 5.
- Verificación de referencias de proyecto por `.csproj`: la hace `scripts/verify-rules.sh`.
- Cobertura y mutation testing.

## Modelo de datos

No hay datos. Tipos nuevos, todos en `tests/Ecommerce.Architecture.Tests`:

```csharp
// Discovery/ModuleAssemblies.cs
public sealed record ModuleAssemblySet(string Module, Assembly? Contracts, Assembly? Core, Assembly? Api);
public static class ModuleAssemblies
{
    public static IReadOnlyList<ModuleAssemblySet> DiscoverModules();      // por regex de nombre
    public static IReadOnlyList<Assembly> DiscoverPlatform();               // Ecommerce.Platform.*
    public static Assembly? DiscoverHost();                                 // Ecommerce.Host
}

// Rules/*.cs: cada regla devuelve los nombres completos de los tipos que la violan.
public static class ArchitectureRules
{
    public static IReadOnlyList<string> ModuleDependsOnOtherModuleInternals(Assembly assembly, string ownModule, IEnumerable<string> otherModules);
    public static IReadOnlyList<string> CoreDependsOnApi(Assembly core, string module);
    public static IReadOnlyList<string> ContractsDependsOnInternals(Assembly contracts, string module);
    public static IReadOnlyList<string> PlatformDependsOnModulesOrHost(Assembly platform);
    public static IReadOnlyList<string> HostDependsOnCore(Assembly host);
    public static IReadOnlyList<string> MutableStaticState(Assembly assembly);
}
```

Descubrimiento: archivos `Ecommerce.*.dll` en `AppContext.BaseDirectory`, cuyo nombre cumple `^Ecommerce\.(?<module>(?!Platform|Host|Architecture|Bff)[A-Za-z0-9]+)\.(?<layer>Contracts|Core|Api)$`. Plataforma: `^Ecommerce\.Platform\.[A-Za-z0-9]+$` (excluye `Ecommerce.Platform.Tests`). Host: `Ecommerce.Host`.

Referencia automática de módulos futuros: el `.csproj` incluye `<ProjectReference Include="..\..\modules\*\src\*\*.csproj" />` (comodín MSBuild; hoy no coincide con nada).

`MutableStaticState` marca: campos `static` que no son `readonly` ni `const`, y campos `static readonly` cuyo tipo es `List<>`, `Dictionary<,>`, `HashSet<>`, `Queue<>`, `Stack<>`, `ConcurrentDictionary<,>` o `ConcurrentBag<>`. Excluye tipos y campos generados por el compilador (atributo `CompilerGeneratedAttribute`, o nombre que empieza con `<`) y el tipo `Program`.

## Nombres nuevos

- Crea: `tests/Ecommerce.Architecture.Tests/Ecommerce.Architecture.Tests.csproj`, `Ecommerce.ArchFixtures`, `Discovery/ModuleAssemblies.cs`, `Discovery/ModuleAssembliesTests.cs`, `tests/Ecommerce.Architecture.Tests/Discovery/ModuleAssembliesTests.cs`, `ModuleAssembliesTests.cs`, `DiscoverModules`, `DiscoverPlatform`, `DiscoverHost`, `Rules/ArchitectureRules.cs`, `ArchitectureRules.cs`, `Rules/BoundaryRulesTests.cs`, `BoundaryRulesTests.cs`, `Rules/StaticStateRulesTests.cs`, `StaticStateRulesTests.cs`, `ContractsDependsOnInternals`, `CoreDependsOnApi`, `ModuleDependsOnOtherModuleInternals`, `PlatformDependsOnModulesOrHost`, `MutableStaticState`, `Module_depending_on_other_module_contracts_is_allowed`, `Module_depending_on_other_module_core_is_reported`, `ModA.Core.ThingA`, `ModB.Core.ThingB`, `ModA.Core.LeaksIntoB`, `ModA.Core.UsesApi`, `ModA.Contracts.UsesCore`, `Platform.UsesModule`, `LeaksIntoB`, `UsesApi`, `UsesCore`, `UsesModule`, `StaticBad`, `StaticOk`.
- Externos (framework, o fuera de esta spec; no se crean aquí): `AppContext.BaseDirectory`, `CompilerGeneratedAttribute`, `ConcurrentBag`, `ConcurrentDictionary`, `Dictionary`, `HashSet`, `Queue`, `OutputType`, `Exe`, `ProjectReference`, `Program`.

## Plan de implementación

1. **Proyecto y descubrimiento.** Crear `tests/Ecommerce.Architecture.Tests/Ecommerce.Architecture.Tests.csproj` (`OutputType` `Exe`; referencias a `Ecommerce.Platform.Abstractions`, `Ecommerce.Platform.Web`, `Ecommerce.Host` y el comodín de módulos; paquetes de test y `NetArchTest.Rules`, versión estable más reciente, MIT, en `Directory.Packages.props`), `Discovery/ModuleAssemblies.cs` y `Discovery/ModuleAssembliesTests.cs`. Agregar a `Ecommerce.slnx`.
2. **Reglas de límites.** Crear `Rules/ArchitectureRules.cs` con las cinco primeras reglas (sin `MutableStaticState`), `Fixtures/` con tipos sintéticos y `Rules/BoundaryRulesTests.cs`. Las pruebas "reales" `Real_*` iteran sobre `DiscoverModules()`, `DiscoverPlatform()` y `DiscoverHost()`.
3. **Estado estático.** Agregar `MutableStaticState` a `ArchitectureRules.cs`, tipos sintéticos y `Rules/StaticStateRulesTests.cs`. Actualizar `docs/platform/testing.md` con la fila "Arquitectura" y la convención de descubrimiento.

Tipos sintéticos (todos en el ensamblado de tests, namespaces `Ecommerce.ArchFixtures.<Caso>`): `ModA.Core.ThingA`, `ModB.Core.ThingB`, `ModA.Core.LeaksIntoB` (depende de `ModB.Core.ThingB`), `ModA.Core.UsesApi` (depende de `ModA.Api.Endpoint`), `ModA.Contracts.UsesCore` (depende de `ModA.Core.ThingA`), `Platform.UsesModule` (depende de `ModA.Core.ThingA`), `StaticOk` (`static readonly int`, `const`) y `StaticBad` (`static int` mutable y `static readonly List<string>`).

## Criterios de aceptación

- [ ] [normal] Build sin warnings, tests y `dotnet format --verify-no-changes` pasan — [manual: comandos del CLAUDE.md]
- [ ] [alto] El descubrimiento encuentra `Ecommerce.Platform.Abstractions`, `Ecommerce.Platform.Web` y `Ecommerce.Host`, y no encuentra módulos hoy — [test] `tests/Ecommerce.Architecture.Tests/Discovery/ModuleAssembliesTests.cs`
- [ ] [alto] El descubrimiento ignora `Ecommerce.Platform.Tests`, `Ecommerce.Architecture.Tests` y `Ecommerce.Host.SmokeTests` — [test] `ModuleAssembliesTests.cs`
- [ ] [alto] `ModuleDependsOnOtherModuleInternals` devuelve `LeaksIntoB` y nada más sobre los tipos sintéticos — [test] `Rules/BoundaryRulesTests.cs` (`Module_depending_on_other_module_core_is_reported`)
- [ ] [alto] La misma regla no reporta nada cuando el módulo depende solo de `Contracts` de otro — [test] `BoundaryRulesTests.cs` (`Module_depending_on_other_module_contracts_is_allowed`)
- [ ] [alto] `CoreDependsOnApi` devuelve `UsesApi`; `ContractsDependsOnInternals` devuelve `UsesCore`; `PlatformDependsOnModulesOrHost` devuelve `UsesModule` — [test] `BoundaryRulesTests.cs`
- [ ] [alto] `MutableStaticState` devuelve los dos campos de `StaticBad` y ninguno de `StaticOk` ni de tipos generados por el compilador — [test] `Rules/StaticStateRulesTests.cs`
- [ ] [alto] Pruebas `Real_*`: ningún módulo descubierto viola las reglas; la plataforma y el Host reales no violan ninguna regla (lista vacía) — [test] `BoundaryRulesTests.cs`, `StaticStateRulesTests.cs`
- [ ] [normal] Agregar un `.csproj` bajo `modules/<M>/src/Ecommerce.<M>.Core/` lo incluye en el descubrimiento sin editar este proyecto — [manual: crear un módulo temporal, comprobar que `DiscoverModules()` lo ve y borrarlo]
- [ ] [normal] `docs/platform/testing.md` describe el proyecto y la convención de descubrimiento — [manual: lectura]
- [ ] [normal] `scripts/verify-rules.sh` no reporta FAIL — [manual: comando]

## Decisiones

- **Sí:** NetArchTest.Rules — decidida con el usuario (ADR 0018 deja abierta la elección entre NetArchTest y ArchUnitNET).
- **Sí:** descubrimiento por convención de nombre, nunca por nombre de módulo — cerrada por ADR 0016.
- **Sí:** las reglas pasan vacías mientras no haya módulos, y se prueban con tipos sintéticos. Motivo: las reglas quedan activas para `Products` sin editar este proyecto.
- **Sí:** el comodín `ProjectReference` a `modules/*/src/*/*.csproj`. Motivo: un módulo copiado queda cubierto sin tocar este proyecto (ADR 0016).
- **Sí:** estado estático detectado por reflexión y no por NetArchTest. Motivo: NetArchTest no inspecciona campos.
- **No:** ArchUnitNET. Motivo: API más pesada que lo necesario hoy.
- **No:** verificar referencias de `.csproj` aquí. Motivo: ya lo hace `verify-rules.sh` (regla 1).

## Riesgos

| Riesgo | Mitigación |
|--------|------------|
| `Ecommerce.Host` referenciado desde un proyecto de tests arrastra `Program` | Es `public partial class Program`; la regla de estático lo excluye por nombre |
| Comodín sin coincidencias podría romper el restore | Se verifica en el paso 1 con `dotnet restore`; MSBuild ignora comodines vacíos |

## Qué no está en esta spec

- Reglas de tenant, permisos, `Result<T>` (grupos 2, 4, 5).
- Tests de módulos (grupo 6).
- Cobertura, mutation testing.
