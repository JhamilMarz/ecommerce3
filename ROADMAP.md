# Roadmap

El estado de cada spec no se lleva aquí: lo muestra `scripts/spec-status.sh` leyendo los encabezados de `specs/`.

## Fase actual: definición de arquitectura

- ADR 0001 a 0019 en `docs/adr/`, todos Aceptados.
- Tooling adaptado a la estructura de ADR 0016 y 0017 (sin código de producto).

## Orden de capacidades (cada una = una sesión de `/spec-plan grupo N`)

| Grupo | Capacidad | ADR | Necesita Keycloak |
|-------|-----------|-----|-------------------|
| 1 | Esqueleto: `Ecommerce.slnx`, `Directory.*.props`, Host, `IModule`, Platform.Abstractions, tests de arquitectura, docker-compose (postgres), health, workflow `ci.yml` | 0001, 0012, 0016, 0019 | No |
| 2 | Contrato de respuesta, `Result<T>`, ProblemDetails, validación, patrón de endpoint y handler | 0010 | No |
| 3 | Persistencia: base DbContext, DbUp por módulo, convenciones | 0007 | No |
| 4 | Modo Standalone: DevAuthHandler, ICurrentUser, ITenantContext, filtro de tenant, Platform.Testing | 0002, 0004, 0018 | No |
| 5 | Permisos, menú, `/api/platform/me` | 0005, 0006 | No |
| 6 | Products CRUD con tests completos | 0013 | No |
| 7 | Keycloak: modo Integrated, realm como código, sincronización de roles, IdpTests | 0003 | Sí |
| 8 | Outbox y eventos (`ProductCreated`) | 0008 | No |
| 9 | Caché HybridCache | 0009 | No |
| 10 | Observabilidad, imagen Docker, workflows `security`, `codeql`, `image`, `nightly` | 0011, 0012, 0019 | No |

## Huecos abiertos

- Compradores van aparte del staff (ADR 0003). Falta ADR del mecanismo (realm propio o mismo realm sin organización) antes del primer módulo real.
- Umbrales de cobertura definitivos: confirmar tras el grupo 6 (ADR 0018).
- Plantilla de repositorio para módulos aislados y `scripts/add-module.sh` (ADR 0016): después del grupo 6.
- Paquetes NuGet de plataforma (ADR 0002): cuando exista un segundo repositorio.
