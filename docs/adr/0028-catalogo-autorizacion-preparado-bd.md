# 0028. Permisos, roles y menú detrás de proveedores, preparados para base de datos

- **Estado:** Propuesto
- **Fecha:** 2026-12-10
- **Refina:** ADR 0005, ADR 0006

## Contexto

ADR 0005 y 0006 declaran permisos, mapeo rol a permisos y menú en código, y dejan la base de datos para una fase 2 (roles propios por tenant, módulos habilitados por tenant). Si la plataforma lee las declaraciones de `IModule` directamente, la fase 2 obliga a reescribir `IPermissionChecker`, `/api/platform/me`, la caché y los tests.

Además, ADR 0006 cachea `/me` "por conjunto de roles", sin tenant. Eso choca con ADR 0009 y la regla 13 (claves de caché siempre con tenant) y deja de ser correcto en cuanto un tenant tenga mapeos propios.

Objetivo: que pasar de código a base de datos sea agregar un adaptador y un script SQL, sin tocar módulos, endpoints ni consumidores.

## Decisión

### 1. Separar declaración de lectura

- Los módulos **declaran** en código (sin cambios para ellos): `IModule.Permissions`, `IModule.Menu`.
- La plataforma **lee** solo a través de proveedores en `Platform.Abstractions`. Ningún consumidor (`IPermissionChecker`, `/me`, validadores, sincronización con Keycloak) lee `IModule` directamente.

```csharp
public interface IPermissionCatalog          // qué permisos existen
{
    ValueTask<IReadOnlyCollection<PermissionDefinition>> GetAllAsync(CancellationToken ct);
}

public interface IRolePermissionProvider     // qué permisos da cada rol
{
    ValueTask<IReadOnlySet<string>> GetPermissionsAsync(
        Guid tenantId, IReadOnlyCollection<string> roles, CancellationToken ct);
}

public interface IMenuProvider               // qué entradas de menú existen
{
    ValueTask<IReadOnlyList<MenuItemDefinition>> GetMenuAsync(Guid tenantId, CancellationToken ct);
}
```

- Firmas asíncronas y con `tenantId` desde el día 1, aunque la implementación en código ignore el tenant. Así la fase 2 no cambia firmas.
- `IPermissionChecker` y `/me` usan estos proveedores. El filtrado del menú por permisos y la poda de padres vacíos viven en un servicio de plataforma (`MenuComposer`), independiente de la fuente.

### 2. Fase 1: adaptadores en código

- `CodePermissionCatalog`, `CodeRolePermissionProvider`, `CodeMenuProvider`: construidos al arrancar desde las declaraciones de los módulos. Inmutables (regla 13).
- Validación al arrancar (`AuthorizationCatalogValidator`), independiente de la fuente: claves de menú únicas, padres existentes, cada `RequiredPermission` y cada permiso de un rol existe en el catálogo. Si falla, el Host no arranca.

### 3. Definiciones como datos planos

`PermissionDefinition`, `RoleDefinition`, `MenuItemDefinition` son `record` con tipos simples (strings, int, bool). Sin delegados, expresiones ni tipos del módulo. Cada campo mapea 1:1 a una columna. Campo `Module` en cada definición para saber de dónde viene.

### 4. Caché por tenant y versionada

- Clave: `{tenantId}:platform:authz:{hashRolesOrdenados}`. Reemplaza "por conjunto de roles" de ADR 0006.
- Tag: `tenant:{tenantId}:authz`. Un cambio de roles o menú de un tenant invalida solo ese tag (`RemoveByTagAsync`). Tag global `authz` para cambios de despliegue.

### 5. Qué puede ir a base de datos y qué no

| Elemento | Fase 1 | Fase 2 | Motivo |
|----------|--------|--------|--------|
| Catálogo de permisos | Código | Código (espejo en BD solo lectura) | Los endpoints los usan como constantes en `.RequirePermission(...)`. Un permiso sin código que lo exija no protege nada |
| Rol a permisos | Código | Código (roles de sistema) + BD (roles del tenant) | Caso de ADR 0005 fase 2 |
| Menú | Código | Código (base) + BD (ajustes por tenant: ocultar, orden, etiqueta) | Las rutas nacen en el frontend y el código. Entradas nuevas solo por BD quedan fuera hasta un ADR propio |
| Módulos habilitados | Todos | `platform.tenant_modules` | Caso de ADR 0006 fase 2 |

### 6. Fase 2: forma reservada en BD

Schema `platform`. No se crea ahora; se reserva para que las definiciones del punto 3 no diverjan:

| Tabla | Columnas clave |
|-------|----------------|
| `permissions` | `code` pk, `module`, `description`, `is_system` |
| `roles` | `tenant_id` null = sistema, `key`, `is_system` |
| `role_permissions` | `tenant_id`, `role_key`, `permission_code` |
| `menu_overrides` | `tenant_id`, `menu_key`, `hidden`, `order`, `label_key` |
| `tenant_modules` | `tenant_id`, `module`, `enabled` |

- Las declaraciones en código actúan como **seed**: al arrancar se sincronizan las filas `is_system = true` (upsert), igual que la sincronización de roles con Keycloak. Las filas de sistema no se editan desde la API.
- Adaptadores fase 2: `CompositeRolePermissionProvider` (código + BD) y `CompositeMenuProvider` (código + overrides). Se eligen con `Platform:Authorization:Source=Code|Database`. Registro en DI: un cambio en `Platform.Web`.

### 7. Tests de contrato

`Platform.Testing` incluye una suite abstracta por proveedor (`RolePermissionProviderContractTests`, `MenuProviderContractTests`). En fase 1 corre contra los adaptadores en código; en fase 2 la misma suite corre contra los adaptadores de BD.

## Alternativas consideradas

- **Leer `IModule` directo y refactorizar en fase 2.** Menos tipos hoy, pero toca checker, `/me`, caché y tests en la migración. Rechazado.
- **Todo en BD desde el día 1.** Ya rechazado en ADR 0005 y 0006: UI y migraciones antes de necesitarlas.
- **Catálogo de permisos editable en BD.** Un permiso solo tiene efecto si un endpoint lo exige en código. Rechazado.

## Consecuencias

- Positivo: fase 2 = script SQL en `platform`, adaptadores nuevos y un cambio de configuración. Módulos, endpoints y `/me` no cambian.
- Positivo: corrige la clave de caché de ADR 0006 para cumplir ADR 0009.
- Negativo: tres interfaces y una suite de contrato más en el grupo 5.
- Abierto: UI y API de administración de roles por tenant (fase 2). Entradas de menú creadas solo en BD (requiere ADR).

## Camino de escalamiento

Con microservicios, cada servicio expone su catálogo en `GET /api/platform/manifest` (ADR 0006). El servicio de plataforma implementa los mismos proveedores leyendo manifiestos + BD. Los consumidores no cambian.
