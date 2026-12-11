# Tests

Decisión y detalle: ADR 0018.

## Herramientas

xUnit v3, Shouldly, NSubstitute, Testcontainers, Respawn, Bogus, ArchUnitNET o NetArchTest, Verify, coverlet, ReportGenerator, Stryker.NET.

## Dónde va cada test

| Tipo | Ubicación |
|------|-----------|
| Unit de módulo | `modules/<Module>/tests/Ecommerce.<Module>.Tests/Unit/` |
| Integración de módulo y aislamiento de tenant | `modules/<Module>/tests/Ecommerce.<Module>.Tests/Integration/` |
| Contratos (snapshots de eventos y respuestas) | `modules/<Module>/tests/Ecommerce.<Module>.Tests/Contracts/` |
| Plataforma | `platform/tests/Ecommerce.Platform.Tests/` |
| Arquitectura | `tests/Ecommerce.Architecture.Tests/` |
| Smoke del Host | `tests/Ecommerce.Host.SmokeTests/` |
| Keycloak real | `tests/Ecommerce.Host.IdpTests/` |

## Reglas

- Tests de módulo: `ModuleTestHost<TModule>` + `TestAuthHandler`. Cada test declara usuario, tenant y roles. Nunca Keycloak.
- PostgreSQL por Testcontainers, un contenedor por colección, Respawn entre tests. Sin mocks de `DbContext`.
- Datos con builders Bogus. Fechas e ids deterministas.
- Mínimo por endpoint: éxito, 400, 401, 403, 404 (si recibe id), aislamiento de tenant.
- Nombre de método: frase en inglés con guiones bajos: `Create_with_duplicated_sku_returns_409`.

## Clases de riesgo para criterios de aceptación

Cada criterio de una spec se etiqueta con su clase:

| Etiqueta | Exigencia |
|----------|-----------|
| `[crítico]` | Auth, permisos, tenant, dinero, estados de negocio, SQL/constraints, idempotencia, datos sensibles. Test asserta status, código de error y estado en base de datos exactos |
| `[alto]` | Reglas de dominio, validadores, códigos de error, eventos. Un test positivo y uno negativo por regla |
| `[normal]` | CRUD y consultas. Camino feliz + un error |

Formato en la spec: `- [ ] [crítico] <criterio> — [test] <ruta del test>`.

Etiquetas de verificación, al final de cada criterio:

| Etiqueta | Uso |
|----------|-----|
| `[test] <ruta del test>` | Un test automatizado lo prueba. Obligatoria para `[crítico]` y `[alto]` en código .NET |
| `` [cmd] `<comando>` `` | Un comando de shell lo prueba: código de salida 0 = cumple. Para infraestructura y configuración (compose, CI, YAML) donde no hay test .NET. Vale como `[test]` para `[crítico]` y `[alto]` |
| `[manual: motivo]` | Solo una persona puede comprobarlo. El pipeline no lo verifica; evitarlo si un comando lo prueba |
| `[n/a: motivo]` | No aplica a esta spec |

`scripts/spec-lint.sh` comprueba estas reglas.

## Umbrales de cobertura (bloquean el PR)

- `platform/` auth, permisos y tenant: branch ≥ 90 %.
- `Core` de cada módulo: líneas ≥ 80 %, branch ≥ 70 %.
- Sin umbral global. Mutation testing nightly en `platform/`, objetivo ≥ 70 %.
- Valores a confirmar tras el módulo de prueba (ADR 0018).
