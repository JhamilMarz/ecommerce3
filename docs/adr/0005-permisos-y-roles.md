# 0005. Modelo de permisos y roles

- **Estado:** Aceptado
- **Fecha:** 2026-12-09
- **Refinado por:** ADR 0028 (lectura por proveedores, forma de BD fase 2)

## Contexto

El IdP (Keycloak, ADR 0003) gestiona usuarios, organizaciones y **roles** (client roles), pero no tiene un concepto de "permiso" granular. Se necesita autorización por acción (`products.product.create`) sin reinventar un sistema de identidad.

## Decisión

Tres niveles:

1. **Permiso** (código): string `<modulo>.<recurso>.<accion>`, por ejemplo `products.product.read`. Cada módulo declara sus permisos en un manifiesto en código (`ProductsPermissions`). Los endpoints exigen permisos, nunca roles: `.RequirePermission(ProductsPermissions.Create)`.
2. **Rol** (Keycloak): client role de `ecommerce-api` con clave en kebab-case, por ejemplo `products-admin`, `products-viewer`, `tenant-admin`. Se asigna a usuarios desde la consola o Admin API de Keycloak (ver ADR 0003, roles por tenant: opción A o B).
3. **Mapeo rol a permisos** (código, fase 1): cada módulo declara qué permisos otorga cada rol. `Platform.Web` une los mapeos de todos los módulos al arrancar. `IPermissionChecker` calcula los permisos efectivos a partir de los roles del token y los cachea por conjunto de roles.

Ejemplo de manifiesto:

```csharp
public static class ProductsPermissions
{
    public const string Read   = "products.product.read";
    public const string Create = "products.product.create";
    public const string Update = "products.product.update";
    public const string Delete = "products.product.delete";
}

// Registro del módulo
permissions.Role("products-viewer").Grants(ProductsPermissions.Read);
permissions.Role("products-admin").Grants(ProductsPermissions.Read, ProductsPermissions.Create,
                                          ProductsPermissions.Update, ProductsPermissions.Delete);
```

- Los roles se sincronizan hacia Keycloak (crear client roles que falten) con un comando de despliegue o un job al arrancar en modo Integrated. Keycloak nunca se edita a mano para roles que existan en código.
- Fase 2 (cuando un tenant necesite roles propios): tabla `platform.tenant_role_permissions` que permite a un tenant definir roles personalizados. `IPermissionChecker` lee código + tabla. Los módulos no cambian.

## Alternativas consideradas

- **Cada permiso como rol en el IdP.** Sin código de mapeo, pero el administrador del tenant asigna decenas de roles por usuario y el token crece. Rechazado.
- **Permisos en una tabla propia desde el día 1.** Más flexible, pero agrega UI y migraciones antes de necesitarlo. Pospuesto a fase 2.
- **OpenFGA (CNCF, modelo Zanzibar).** Estándar para autorización a nivel de recurso ("este usuario puede editar esta tienda"). Excesivo hoy. Candidato si aparece autorización por recurso o jerarquías complejas.

## Consecuencias

- Positivo: los permisos viajan con el código y se versionan con él. Tests deterministas.
- Positivo: El IdP queda como fuente de verdad de "quién tiene qué rol en qué tenant".
- Negativo: cambiar qué permisos da un rol requiere despliegue (hasta fase 2).

## Camino de escalamiento

Al separar microservicios, cada servicio conoce solo los mapeos de sus módulos. Los roles siguen en el IdP, compartidos por todos los servicios.
