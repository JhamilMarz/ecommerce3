# 0015. Política de dependencias y licencias

- **Estado:** Propuesto
- **Fecha:** 2026-12-09

## Contexto

Varias dependencias comunes cambiaron de licencia en poco tiempo: Zitadel (Apache a AGPL, 2025), MediatR, MassTransit y FluentAssertions (a comerciales, 2025). Se quiere evitar quedar atrapado.

## Decisión

Antes de agregar una dependencia, evaluar en este orden:

1. **¿Existe un estándar?** (OIDC, RFC 9457, OpenTelemetry, SQL). Programar contra el estándar, no contra el producto.
2. **¿Lo trae .NET?** (`HybridCache`, `JwtBearer`, `ProblemDetails`, `OpenApi`). Preferirlo.
3. **Herramienta open source** con:
   - licencia permisiva (MIT, Apache 2.0, BSD). AGPL / SSPL / BSL / "source available" requieren ADR propio;
   - preferencia por gobernanza de fundación (CNCF, Linux Foundation, .NET Foundation, Apache);
   - actividad y comunidad comprobables.
4. **Construir** solo si nada encaja, registrándolo en un ADR.

Reglas de protección:

- Toda dependencia externa importante va detrás de una abstracción de plataforma (`IEventPublisher`, `ICurrentUser`). Cambiarla toca un adaptador, no los módulos.
- Versiones centralizadas en `Directory.Packages.props` (Central Package Management).
- CI verifica licencias de paquetes NuGet contra una lista permitida (ADR 0019).
- Si una dependencia cambia de licencia: congelar en la última versión con licencia aceptada y abrir ADR de reemplazo.

Elecciones actuales bajo esta política:

| Necesidad | Elegido | Licencia | Evitado |
|-----------|---------|----------|---------|
| Identidad | Keycloak | Apache 2.0, CNCF | Zitadel (AGPL) |
| Mensajería / outbox | Wolverine (detrás de `IEventPublisher`) | MIT | MediatR, MassTransit (comerciales) |
| Validación | FluentValidation | Apache 2.0 | — |
| Migraciones | DbUp | MIT | — |
| Tests | xUnit v3, Shouldly, NSubstitute, Testcontainers, Respawn, Bogus | Apache / BSD / MIT | FluentAssertions 8 (comercial), Moq (incidente SponsorLink) |
| Observabilidad | OpenTelemetry | Apache 2.0, CNCF | SDK de proveedor |

Riesgo conocido: Wolverine pertenece a una empresa (JasperFx). Mitigado por la abstracción; plan B: outbox propio simple.
