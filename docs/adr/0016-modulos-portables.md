# 0016. Módulos portables y estructura del repositorio

- **Estado:** Propuesto
- **Fecha:** 2026-12-09

## Contexto

Se quiere desarrollar un módulo en otra carpeta o repositorio, con todo lo suyo, e integrarlo aquí copiando su carpeta. Las herramientas (por ejemplo `verify-rules.sh`) no deben depender de nombres de módulos concretos.

## Decisión

### Un módulo = una carpeta autocontenida

```
modules/Products/
  MODULE.md                    # contexto del módulo (ADR 0017)
  src/
    Ecommerce.Products.Contracts/
    Ecommerce.Products.Core/
    Ecommerce.Products.Api/    # expone ProductsModule : IModule
  tests/
    Ecommerce.Products.Tests/  # unit + integración, solo módulo + plataforma
  db/
    001__create_product.sql
```

Repositorio principal:

```
platform/        # src y tests de la plataforma (futuro: paquetes NuGet)
modules/         # una carpeta por módulo
host/            # Ecommerce.Host: compone plataforma + módulos
tests/           # transversales: Architecture.Tests, Host.SmokeTests
docker/          # init de postgres, realm de keycloak
scripts/         # verify-rules.sh y herramientas genéricas
docs/            # adr/, platform/
Directory.Build.props, Directory.Packages.props, Ecommerce.slnx
```

### Contrato de un módulo

- Implementa `IModule` (de `Platform.Abstractions`): `AddServices`, `MapEndpoints`, `Permissions`, `Menu`, `Schema` (nombre del schema y carpeta `db/`).
- Solo referencia `platform/*` y `Contracts` de otros módulos.
- Sin `Directory.Packages.props` propio: hereda las versiones del repositorio que lo contiene.
- Sus tests levantan **solo** el módulo + plataforma (`ModuleTestHost<ProductsModule>` de `Platform.Testing`). Así se prueban fuera del Host.

### Desarrollo aislado

- Repositorio plantilla `ecommerce-module-template` (o `dotnet new` template) con la misma estructura: `platform/` como referencia (submódulo o paquetes NuGet), `modules/<Nuevo>/`, un `DevHost` mínimo, `docker-compose.yml` solo con postgres, y los mismos `scripts/`.
- El módulo se desarrolla y prueba allí en modo Standalone, sin conocer otros módulos.

### Integración

| Método | Cuándo |
|--------|--------|
| **Copiar `modules/<M>/`** + 1 línea en el Host (`.AddModule<ProductsModule>()`) + agregar proyectos a `Ecommerce.slnx` | Simple, una vez. Recomendado al inicio |
| `git subtree add/pull` | Si el módulo sigue evolucionando en su repo y se quiere conservar historial |
| Paquete NuGet del módulo | Equipos separados a escala; el Host referencia versiones |

Regla: tras integrar por copia, la fuente de verdad es este repositorio. No se editan dos copias.

### Herramientas genéricas

- `scripts/verify-rules.sh` descubre los módulos por convención (`modules/*/`), nunca por nombre. Las reglas de esquema, códigos de error y dependencias se evalúan por módulo con su `MODULE.md` y su `db/`.
- El mismo script viaja en la plantilla de módulo, así el módulo cumple las reglas antes de llegar aquí.
- Un `scripts/add-module.sh <ruta>` (futuro) puede automatizar copia, `Ecommerce.slnx` y registro.

## Consecuencias

- Positivo: copiar un módulo es copiar una carpeta; separarlo como microservicio es lo mismo en sentido inverso.
- Negativo: hay que mantener la plantilla al día con la plataforma. Mitigación: plataforma como paquetes NuGet versionados (ADR 0002).
- Cambia rutas previstas en el template de specs (`src/Modules`, `Notes/Scripts`, `ContextBD.md`): adaptar `verify-rules.sh`, skills y agentes (ADR 0017).
