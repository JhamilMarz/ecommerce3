# Roadmap

El estado de cada spec no se lleva aquí: lo muestra `scripts/spec-status.sh` leyendo los encabezados de `specs/`.

## Fase actual: definición de arquitectura

- ADR 0001 a 0019 Aceptados; 0020 a 0028 Propuestos.
- Tooling adaptado a la estructura de ADR 0016 y 0017 (sin código de producto).

## Orden de capacidades (cada una = una sesión de `/spec-plan grupo N`)

| Grupo | Capacidad | ADR | Necesita Keycloak |
|-------|-----------|-----|-------------------|
| 1 | Esqueleto: `Ecommerce.slnx`, `Directory.*.props`, Host, `IModule`, Platform.Abstractions, tests de arquitectura, docker-compose (postgres), health, workflow `ci.yml` | 0001, 0012, 0016, 0019 | No |
| 2 | Contrato de respuesta, `Result<T>`, ProblemDetails, validación, patrón de endpoint y handler | 0010 | No |
| 3 | Persistencia: base DbContext, DbUp por módulo, convenciones | 0007 | No |
| 4 | Modo Standalone: DevAuthHandler, ICurrentUser, ITenantContext, filtro de tenant, Platform.Testing | 0002, 0004, 0018 | No |
| 5 | Permisos, menú, `/api/platform/me`, proveedores de autorización | 0005, 0006, 0028 | No |
| 6 | Products CRUD con tests completos | 0013 | No |
| 7 | Keycloak: modo Integrated, realm como código, sincronización de roles, IdpTests | 0003 | Sí |
| 8 | Outbox y eventos (`ProductCreated`) | 0008 | No |
| 9 | Caché HybridCache | 0009 | No |
| 10 | Observabilidad, imagen Docker, workflows `security`, `codeql`, `image`, `nightly` | 0011, 0012, 0019 | No |
| 11 | Seguridad base: rate limiting, headers, Data Protection keys, audit log | 0024 | No |
| 12 | Almacenamiento: `IObjectStorage` S3, URLs prefirmadas, imágenes de Products en R2 | 0023 | No |
| 13 | BFF Admin: OIDC con Keycloak, cookie, YARP, CSRF | 0022 | Sí |
| 14 | Servicio Media: Host propio, SeaweedFS, subida y entrega de videos | 0023, 0001 | No |
| 15 | Privacidad: `IPersonalDataProvider`, export y anonimización, retención, `docs/compliance/` | 0027 | No |
| 16 | Producción: Caddy, pgBackRest, staging, runbooks, release-please, prueba de carga | 0025, 0026 | Sí |

## Huecos abiertos

- Grupo 1 cubierto por SPEC 01 a 05. Diferido de ese grupo:
  - `Permissions` y `Menu` en `IModule`: grupo 5 (ADR 0005, 0006, 0028).
  - Carpeta de scripts SQL en `ModuleSchema` y check de PostgreSQL en `/health/ready`: grupo 3 (ADR 0007).
  - Dockerfile, smoke con imagen, Dependabot `docker`, requerir el check `security` en `main`, filtros por ruta de CI (ADR 0019): grupo 10.
  - Instalar SDK .NET 10 (local tiene 8.0.134) antes de `/spec-run 01`.

- Pipeline de specs en paralelo (worktrees, PostgreSQL de tests aislado, cola de merge): diferido por ADR 0029 hasta medir el pipeline en serie. Auto-merge nativo de GitHub cuando la protección de `main` esté configurada.

- Asesoría legal antes de producción: política de privacidad, términos, cookies, obligaciones por país (ADR 0027).
- Compradores van aparte del staff (ADR 0003). Falta ADR del mecanismo (realm propio o mismo realm sin organización) antes del primer módulo real y antes de `Ecommerce.Bff.Store`.
- Framework del frontend: ADR pendiente (ADR 0022).
- Variantes de imágenes (miniaturas) y transcodificación de videos: se deciden en las specs de los grupos 12 y 14.
- Umbrales de cobertura definitivos: confirmar tras el grupo 6 (ADR 0018).
- Plantilla de repositorio para módulos aislados y `scripts/add-module.sh` (ADR 0016): después del grupo 6.
- Paquetes NuGet de plataforma (ADR 0002): cuando exista un segundo repositorio.
