# Convenciones

Documento normativo. Las hard rules de `CLAUDE.md` mandan; aquí está el detalle. Decisiones de fondo: ADR 0001, 0002, 0010, 0016.

> Las secciones marcadas **(la define la spec NN)** se completan cuando esa spec se implemente. Hasta entonces, una spec que las necesite debe decidirlas.

## Estructura del repositorio

```
platform/
  src/Ecommerce.Platform.Abstractions/   # ICurrentUser, ITenantContext, IPermissionChecker, IClock, Result<T>, Error, IModule
  src/Ecommerce.Platform.Web/            # auth, permisos, menú, ProblemDetails, Result -> HTTP
  src/Ecommerce.Platform.Data/           # base DbContext, filtro de tenant, DbUp
  src/Ecommerce.Platform.Messaging/      # IEventPublisher, outbox, inbox
  src/Ecommerce.Platform.Observability/
  src/Ecommerce.Platform.Testing/        # ModuleTestHost<T>, TestAuthHandler, fixtures PostgreSQL
  tests/Ecommerce.Platform.Tests/
modules/<Module>/                        # autocontenido, copiable (ADR 0016)
host/Ecommerce.Host/
tests/Ecommerce.Architecture.Tests/
tests/Ecommerce.Host.SmokeTests/
tests/Ecommerce.Host.IdpTests/
docker/postgres/init/   docker/keycloak/
```

## Estructura de un módulo

```
modules/<Module>/
  MODULE.md
  src/Ecommerce.<Module>.Contracts/      # interfaces públicas, DTOs públicos, eventos de integración
  src/Ecommerce.<Module>.Core/
    Domain/                              # entidades, value objects, reglas
    Features/<Feature>/                  # un caso de uso por carpeta
      <Feature>Request.cs
      <Feature>Validator.cs
      <Feature>Handler.cs
      <Feature>Response.cs
    Persistence/<Module>DbContext.cs
    <Module>Errors.cs                    # catálogo de Error del módulo
    <Module>Permissions.cs
  src/Ecommerce.<Module>.Api/
    <Module>Module.cs                    # : IModule (servicios, endpoints, permisos, menú, schema)
    Endpoints/<Feature>Endpoint.cs
  tests/Ecommerce.<Module>.Tests/
    Unit/   Integration/   Contracts/
  db/NNN__slug.sql
```

## Nombres

- Proyectos y namespaces: `Ecommerce.<Module>.<Layer>`, `Ecommerce.Platform.<Part>`.
- Schema PostgreSQL: nombre del módulo en snake_case (`products`). Tablas en singular snake_case (`product`).
- Scripts: `NNN__verbo_objeto.sql` (`001__create_product.sql`), numeración por módulo.
- Permisos: `<module>.<resource>.<action>` en minúsculas (`products.product.create`).
- Roles: kebab-case (`products-admin`).
- Errores: `<Module>.<Name>` en PascalCase (`Products.SkuDuplicated`).
- Rutas: `/api/v1/<module>/<resource>` en plural y kebab-case.
- Eventos de integración: pasado (`ProductCreated`), con sufijo de versión si cambia la forma (`ProductCreatedV2`).

## Patrón de endpoint

**(la define la spec del grupo 2)**: firma exacta, `[FromBody]`, `.WithName`, `.WithSummary`, `.RequirePermission`, traducción `Result<T>` a HTTP.

## Patrón de handler

**(la define la spec del grupo 2)**: interfaz del handler, validación con `IValidator<T>`, registro en DI.

## Ids, fechas y concurrencia

- Ids `uuid` v7 generados en la aplicación.
- Fechas `timestamptz`, siempre UTC, obtenidas de `IClock`.
- Concurrencia optimista con `xmin` en entidades editables.
