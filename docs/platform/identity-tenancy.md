# Identidad, tenants, permisos y menú

Decisiones: ADR 0002, 0003, 0004, 0005, 0006, 0028.

## Conceptos

| Concepto | Dónde vive | Nota |
|----------|-----------|------|
| Usuario | Keycloak (realm `ecommerce`) | `sub` del token |
| Tenant | Keycloak Organization | id uuid = `tenant_id` |
| Rol | Client role de `ecommerce-api` en Keycloak | kebab-case |
| Permiso | Código del módulo (`<Module>Permissions`) | `<module>.<resource>.<action>`; siempre en código |
| Rol a permisos | Código del módulo, leído por `IRolePermissionProvider` | fase 2: + `platform.role_permissions` por tenant |
| Menú | Código del módulo (`IModule.Menu`), leído por `IMenuProvider` | filtrado por permisos; fase 2: + `platform.menu_overrides` |

Un usuario de staff pertenece a **una sola** organización (ADR 0003, opción A). Token con más de una organización: 403 `Platform.AmbiguousTenant`.

## Abstracciones (únicas que ven los módulos)

- `ICurrentUser`: `UserId`, `IsAuthenticated`.
- `ITenantContext`: `TenantId`.
- `IPermissionChecker`: `Has(string permission)`, permisos efectivos.
- Endpoint: `.RequirePermission(<Module>Permissions.X)`.

## Proveedores de autorización (plataforma, ADR 0028)

Los módulos declaran; la plataforma lee solo por proveedores. Nadie fuera de los adaptadores lee `IModule.Permissions` o `IModule.Menu`.

| Proveedor | Fase 1 | Fase 2 |
|-----------|--------|--------|
| `IPermissionCatalog` | `CodePermissionCatalog` | igual (espejo en BD solo lectura) |
| `IRolePermissionProvider` | `CodeRolePermissionProvider` | `CompositeRolePermissionProvider` (código + BD) |
| `IMenuProvider` | `CodeMenuProvider` | `CompositeMenuProvider` (código + overrides) |

- Firmas asíncronas con `tenantId` desde fase 1.
- Fuente: `Platform:Authorization:Source=Code|Database`.
- Caché: clave `{tenantId}:platform:authz:{hashRoles}`, tag `tenant:{tenantId}:authz`.
- Validación al arrancar sobre la fuente activa: claves únicas, padres existentes, permisos existentes.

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
