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

## Huecos menores

Qué puede decidir el `spec-implementer` cuando la spec no lo dice, y qué no. Lo leen `spec-implementer`, `spec-verifier` y `/spec-plan`.

**Regla general:** si cambiar la elección después obliga a tocar otro módulo, un cliente, la base de datos, un `MODULE.md` o `docs/platform/*`, es **bloqueante**. Si no, es **menor**.

**Menor.** El implementer aplica las convenciones de este documento, sigue trabajando y lo registra en su reporte como `ASSUMED: <qué> — <regla usada>`:

- Nombres de miembros privados o internos, variables locales y helpers privados.
- Nombres de métodos de test y de clases auxiliares de test, si la spec no los da.
- Archivo donde va un tipo que la spec nombra, según la estructura de este documento.
- Valores de datos de test, salvo los que fija el criterio.
- Texto de los logs, sin datos personales (regla 14).
- Comentarios y orden del código cuando el comportamiento no cambia.

**Bloqueante.** Nunca se asume; el implementer reporta un `GAP`:

- API pública: tipos y miembros de `Contracts`, firmas públicas de `platform/*`.
- Endpoints: ruta, verbo, forma del request y del response, status, código de error.
- SQL: tablas, columnas, tipos, constraints, índices, número de script.
- Permisos, roles, menú, tenant, autenticación.
- Paquete NuGet nuevo, proyecto nuevo, evento de integración (nombre o payload).
- Versión de un paquete, del SDK o de una herramienta; comando, flag o archivo de configuración de una herramienta. Salen solo de `## Verificación de herramientas` de la spec. Si la spec no lo fija, o el comando fijado falla tal como está escrito, es `GAP`.
- Claves de configuración y variables de entorno.
- Reglas de negocio visibles: validaciones, límites, valores por defecto.
- Cualquier cosa que contradiga la spec, un ADR o una hard rule.
- Cambiar un test existente (regla 19).

**Control.** El `spec-verifier` revisa cada `ASSUMED`: uno que cae en la lista bloqueante es una desviación bloqueante. Más de 5 `ASSUMED` en una spec indica que la spec es vaga: el verifier lo anota como observación para `/spec-plan`, sin bloquear.

