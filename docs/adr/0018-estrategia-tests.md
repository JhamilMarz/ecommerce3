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
- Cobertura: se reporta, sin umbral obligatorio al inicio. Umbral a decidir después del módulo de prueba.
- Toda spec etiqueta sus criterios de aceptación con el test que los verifica (`[test] ruta`).
