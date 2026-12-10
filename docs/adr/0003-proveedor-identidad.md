# 0003. Proveedor de identidad: Keycloak (OIDC)

- **Estado:** Aceptado (reemplaza la elección previa de Zitadel)
- **Fecha:** 2026-12-09

## Contexto

El sistema es multitenant. No se quiere construir login, registro, MFA, recuperación de contraseña, federación ni gestión de usuarios. Se prefiere un estándar abierto (OIDC / OAuth 2.0) y una herramienta open source.

Zitadel se eligió primero, pero cambió de Apache 2.0 a AGPL 3.0 con la v3 (marzo 2025). Requisito nuevo: **minimizar el riesgo de un cambio de licencia futuro** (ver ADR 0015).

## Criterios

1. Licencia permisiva (Apache 2.0 / MIT).
2. **Gobernanza neutral**: código y marca en una fundación (CNCF, Linux Foundation, Apache). Una empresa sola no puede relicenciar.
3. Multitenancy nativa en la versión open source.
4. Certificación OpenID / soporte FAPI (estándar de banca).
5. Madurez y comunidad.
6. Consumo de recursos.

## Opciones evaluadas

| Opción | Licencia | Gobernanza | Multitenant OSS | Banca / FAPI | Notas |
|--------|----------|------------|-----------------|--------------|-------|
| **Keycloak** | Apache 2.0 | **CNCF (Incubating, desde 2023)** | Sí: Organizations (GA en 26.0) | Sí, FAPI, muy usado en banca | Java, más RAM (~0,5–1 GB) |
| Janssen Project (Gluu) | Apache 2.0 | Linux Foundation | Parcial | Sí, FAPI | Pesado, comunidad pequeña |
| Ory (Kratos + Hydra + Keto) | Apache 2.0 | Empresa (Ory) | **No**: Kratos OSS es single-tenant; multitenancy solo en Ory Network / OEL comercial | Hydra certificado | Open core, varias piezas que integrar |
| Casdoor | Apache 2.0 | Empresa (Casbin) | Sí (organizations) | No | Comunidad menor, historial de seguridad irregular |
| Authentik | MIT + módulos enterprise | Empresa | Parcial (brands) | No | Open core |
| Logto | MPL 2.0 | Empresa | Sí (organizations) | No | Open core, orientado a SaaS cloud |
| Zitadel | AGPL 3.0 (desde v3) | Empresa | Sí | Parcial | Descartado por licencia |
| OpenIddict | Apache 2.0 | Comunidad | N/A (librería .NET) | Depende de ti | Es construir el IdP: reinventar |

## Decisión

- **Keycloak** (self-hosted) es el proveedor de identidad. La API solo valida tokens; nunca maneja contraseñas.
- Razón principal: es el único candidato que cumple a la vez licencia permisiva, gobernanza de fundación (CNCF), multitenancy en la versión gratuita y estándar de banca.
- Mapeo de conceptos:
  - **Realm** = entorno / producto (un realm `ecommerce`). No un realm por tenant.
  - **Organization** = **tenant** (ADR 0004). Id uuid.
  - **Client** `ecommerce-api` (bearer-only / resource server), `ecommerce-web` (SPA, PKCE), clientes máquina (client credentials).
  - **Client roles** de `ecommerce-api` = roles de la aplicación (ADR 0005).
- La API valida JWT con `Microsoft.AspNetCore.Authentication.JwtBearer` (estándar, sin SDK de Keycloak): issuer, audience, firma vía JWKS.
- Claims (a validar en el spike de la spec de auth):
  - `sub`: userId.
  - `organization` (scope `organization`, mapper con id): tenant.
  - `resource_access.ecommerce-api.roles`: roles.
- La traducción de claims a `ICurrentUser` / `ITenantContext` vive en un solo adaptador en `Platform.Web`. Cambiar de IdP = cambiar ese adaptador.
- Configuración del realm como código: export JSON versionado en `docker/keycloak/realm-ecommerce.json`, importado al arrancar en desarrollo.
- Keycloak usa el mismo servidor PostgreSQL, base separada `keycloak`.

## Consecuencias

- Positivo: OIDC estándar; la API es portable a cualquier IdP OIDC.
- Positivo: si algún día Keycloak cambiara, la gobernanza CNCF hace improbable un relicenciamiento y el fork sería viable.
- Negativo: Keycloak consume más memoria que Zitadel o Casdoor. Aceptable; corre solo en perfil `idp` (ADR 0012) y no es necesario en modo Standalone.
- **Decidido (opción A):** en Keycloak los roles de un usuario son globales en el realm, no por organización. Un usuario de staff pertenece a **una sola** organización (tenant); sus roles viven en Keycloak.
  - Si el token trae más de una organización, la API responde 403 (`Platform.AmbiguousTenant`).
  - Descartada por ahora (opción B): usuarios en varios tenants con roles distintos, con asignación rol-por-tenant en `platform.tenant_user_roles`. Se reabre con un ADR nuevo si el negocio lo pide.
- **Decidido:** los compradores (clientes finales) van **aparte** del staff: no son miembros de la organización del tenant. El mecanismo (realm propio `customers`, o mismo realm sin organización con el tenant de la tienda resuelto por la tienda visitada) se decide en un ADR nuevo antes del primer módulo real.

## Camino de escalamiento

Keycloak escala en clúster (Infinispan embebido) sobre PostgreSQL. Operador oficial para Kubernetes.
