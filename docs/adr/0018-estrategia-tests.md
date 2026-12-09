# 0018. Estrategia de tests

- **Estado:** Propuesto
- **Fecha:** 2026-12-09

## Herramientas

xUnit v3, Shouldly, NSubstitute, Testcontainers (PostgreSQL y Keycloak), Respawn, Bogus, ArchUnitNET o NetArchTest, coverlet, Verify (snapshots de contratos). Todas MIT / Apache / BSD (ADR 0015).

## Niveles

| Nivel | Dónde | Qué prueba | Infraestructura | Cuándo corre |
|-------|-------|------------|-----------------|--------------|
| Unit | `modules/<M>/tests/<M>.Tests/Unit` | Dominio, handlers, validadores | Ninguna (fakes) | Siempre |
| Integración de módulo | `modules/<M>/tests/<M>.Tests/Integration` | Endpoint a base de datos real, solo el módulo + plataforma | Testcontainers PostgreSQL, auth de test | Siempre (PR) |
| Aislamiento de tenant | Igual | Usuario del tenant A no lee, edita ni borra datos de B, por endpoint | Igual | Siempre |
| Contratos | Igual | Forma JSON de eventos de integración y respuestas públicas (snapshot) | Ninguna | Siempre |
| Arquitectura | `tests/Architecture.Tests` | Módulos no se referencian, Core no depende de Api, sin estado estático | Ninguna | Siempre |
| Plataforma | `platform/tests/` | Auth, permisos, menú, tenant filter, outbox | Testcontainers | Siempre |
| IdP real | `tests/Host.IdpTests` | Token real de Keycloak, mapeo de claims y roles | Testcontainers Keycloak | Nightly y PR que toquen auth |
| Smoke | `tests/Host.SmokeTests` | Imagen Docker arranca, health OK, 1 request autenticado | docker compose | PR a main |

## Reglas

- Auth en tests: `TestAuthHandler` de `Platform.Testing`; cada test declara usuario, tenant y roles. Nunca Keycloak en tests de módulo.
- Base de datos: un contenedor PostgreSQL por colección de tests, scripts de `db/` aplicados con DbUp al iniciar, Respawn entre tests. No mocks de `DbContext`.
- Datos: builders con Bogus; ids y fechas deterministas vía `IClock` falso.
- Mínimo por endpoint: éxito, 400 (validación), 401, 403 (sin permiso), 404 cuando aplica, aislamiento de tenant.
- Nombres: `Metodo_Escenario_Resultado` o frase en inglés (`Create_with_duplicated_sku_returns_409`). Decidir en `docs/platform/testing.md`.
- Cobertura: ver sección siguiente.
- Toda spec etiqueta sus criterios de aceptación con el test que los verifica (`[test] ruta`).

## Cobertura: qué cubrir y bajo qué criterio

Principio: **la cobertura se diseña por riesgo, no por porcentaje.** Un porcentaje alto con aserciones débiles no protege nada. El porcentaje es una alarma, no la meta.

### Clases de riesgo

| Clase | Qué incluye | Criterio obligatorio |
|-------|-------------|----------------------|
| **Crítico** | Autenticación, autorización y permisos; aislamiento de tenant; dinero (precios, totales, impuestos, descuentos); transiciones de estado de negocio (pedido, pago); scripts SQL y constraints; idempotencia de consumidores y outbox; datos sensibles en logs y respuestas | Cada escenario listado en la spec tiene un test que asserta el resultado exacto (status, código de error, estado en base de datos). Matriz completa: cada endpoint con 401, 403 y aislamiento de tenant. Mutation testing nightly |
| **Alto** | Reglas e invariantes de dominio, validadores, traducción de `Error` a HTTP, eventos publicados | Cada regla de negocio tiene al menos un test positivo y uno negativo. Cada código de error del `MODULE.md` tiene al menos un test que lo produce |
| **Normal** | CRUD simple, consultas y paginación | Test de integración del camino feliz y de un caso de error por endpoint |
| **Sin test propio** | DTOs, records sin lógica, wiring de DI, `Program.cs`, mapeos triviales, código generado | Cubierto indirectamente por smoke e integración. Se excluye de la métrica con `[ExcludeFromCodeCoverage]` solo en esos tipos |

Cada spec clasifica sus criterios de aceptación con la clase de riesgo, y el verificador exige el criterio correspondiente.

### Métricas y umbrales

- Herramientas: coverlet (recolección), ReportGenerator (reporte en el resumen del job de CI), Stryker.NET (mutation testing). Todas open source.
- Se mide **branch coverage** además de líneas.
- Umbrales que bloquean el PR (a confirmar tras el módulo de prueba):
  - `platform/` auth, permisos y tenant: branch ≥ 90 %.
  - `Core` de cada módulo: líneas ≥ 80 %, branch ≥ 70 %.
  - Sin umbral global del repositorio.
- Mutation testing (Stryker.NET) nightly sobre lo Crítico de `platform/`; mutation score ≥ 70 % como objetivo, no bloqueante al inicio.
- Opcional a futuro: cobertura del diff (solo líneas nuevas) con Codecov, gratuito en repositorios públicos.

### Lo que la cobertura no reemplaza

- Revisión del verificador: un test que existe pero asserta algo débil ("no es 500") es FAIL.
- Tests de arquitectura y la matriz de tenants, que verifican propiedades globales que la cobertura no ve.
