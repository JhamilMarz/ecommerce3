# Identidad, tenants, permisos y menú

Decisiones: ADR 0002, 0003, 0004, 0005, 0006.

## Conceptos

| Concepto | Dónde vive | Nota |
|----------|-----------|------|
| Usuario | Keycloak (realm `ecommerce`) | `sub` del token |
| Tenant | Keycloak Organization | id uuid = `tenant_id` |
| Rol | Client role de `ecommerce-api` en Keycloak | kebab-case |
| Permiso | Código del módulo (`<Module>Permissions`) | `<module>.<resource>.<action>` |
| Rol a permisos | Código del módulo, unido por la plataforma | fase 2: tabla por tenant |
| Menú | Código del módulo (`IModule.Menu`) | filtrado por permisos |

Un usuario de staff pertenece a **una sola** organización (ADR 0003, opción A). Token con más de una organización: 403 `Platform.AmbiguousTenant`.

## Abstracciones (únicas que ven los módulos)

- `ICurrentUser`: `UserId`, `IsAuthenticated`.
- `ITenantContext`: `TenantId`.
- `IPermissionChecker`: `Has(string permission)`, permisos efectivos.
- Endpoint: `.RequirePermission(<Module>Permissions.X)`.

## Modos

| | Standalone | Integrated |
|--|-----------|------------|
| Configuración | `Platform:Mode=Standalone` | `Platform:Mode=Integrated` |
| Usuario | `DevAuthHandler` desde `appsettings.Development.json` | JWT de Keycloak |
| Infraestructura | Solo PostgreSQL | PostgreSQL + Keycloak |
| Producción | Prohibido: el Host no arranca | Obligatorio |

## Claims de Keycloak

**(la define la spec del grupo 7, tras un spike)**: nombres exactos de claims (`organization`, `resource_access.ecommerce-api.roles`), mappers del realm, audiencia.

## Endpoint `/api/platform/me`

**(la define la spec del grupo 5)**: forma de la respuesta (usuario, tenant, permisos, menú).
