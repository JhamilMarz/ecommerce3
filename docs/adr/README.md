# Architecture Decision Records

Registro de decisiones de arquitectura de Ecommerce3. Cada ADR explica una decisión, su contexto, las alternativas y sus consecuencias.

## Principios rectores

1. **Infraestructura mínima primero.** Arrancar con lo justo (API + PostgreSQL + Keycloak). Cada pieza nueva de infraestructura necesita una razón medible.
2. **Migración fácil a mediana y gran escala.** Las abstracciones se diseñan hoy para que Redis, Kafka o varios servicios se agreguen por configuración o por un cambio de adaptador, no por reescritura.
3. **No reinventar la rueda.** Antes de construir algo transversal, evaluar un estándar o una herramienta open source madura (también las usadas en banca). Construir solo si ninguna encaja.
4. **Solo negocio en los módulos.** Auth, tenants, permisos, menú, formato de respuesta, logs y mensajería se heredan de la plataforma.

## Estados

`Propuesto` (en discusión), `Aceptado`, `Reemplazado por NNNN`, `Obsoleto`.

## Índice

| ADR | Título | Estado |
|-----|--------|--------|
| [0001](0001-monolito-modular.md) | Monolito modular preparado para microservicios | Aceptado |
| [0002](0002-plataforma-heredada.md) | Plataforma heredada y modos Standalone / Integrated | Aceptado |
| [0003](0003-proveedor-identidad.md) | Proveedor de identidad: Keycloak (OIDC) | Aceptado |
| [0004](0004-multitenancy-logico.md) | Multitenancy con aislamiento lógico | Aceptado |
| [0005](0005-permisos-y-roles.md) | Modelo de permisos y roles | Aceptado |
| [0006](0006-menu.md) | Menú declarado por módulo y filtrado por permisos | Aceptado |
| [0007](0007-persistencia.md) | PostgreSQL, schema por módulo y scripts SQL versionados | Aceptado |
| [0008](0008-comunicacion-entre-modulos.md) | Comunicación entre módulos: contratos, eventos y outbox | Aceptado |
| [0009](0009-cache.md) | Caché con HybridCache, Redis opcional | Aceptado |
| [0010](0010-contrato-respuesta-errores.md) | Contrato de respuesta y errores | Aceptado |
| [0011](0011-observabilidad.md) | Observabilidad con OpenTelemetry | Aceptado |
| [0012](0012-despliegue.md) | Docker, volúmenes y despliegue | Aceptado |
| [0013](0013-modulo-prueba-productos.md) | Módulo de prueba "Productos" (walking skeleton) | Aceptado |
| [0014](0014-proceso-spec-driven.md) | Proceso: de ADR a specs | Aceptado |
| [0015](0015-politica-dependencias.md) | Política de dependencias y licencias | Aceptado |
| [0016](0016-modulos-portables.md) | Módulos portables y estructura del repositorio | Aceptado |
| [0017](0017-estructura-contexto.md) | Estructura de contexto para personas y agentes | Aceptado |
| [0018](0018-estrategia-tests.md) | Estrategia de tests | Aceptado |
| [0019](0019-ci-github-actions.md) | CI/CD con GitHub Actions | Aceptado |
| [0020](0020-licencia-repositorio.md) | Licencia: todos los derechos reservados | Propuesto |
| [0021](0021-pagos-y-facturacion.md) | Sin pasarela de pagos ni facturación electrónica | Propuesto |
| [0022](0022-frontend-bff.md) | Frontend con BFF | Propuesto |
| [0023](0023-almacenamiento-archivos.md) | Archivos: R2 para imágenes, servicio Media con SeaweedFS | Propuesto |
| [0024](0024-seguridad-base.md) | Seguridad base: OWASP ASVS nivel 2 | Propuesto |
| [0025](0025-ambientes-hosting-backups.md) | Ambientes, hosting, backups y recuperación | Propuesto |
| [0026](0026-releases-y-migraciones.md) | Releases, versionado y migraciones sin downtime | Propuesto |
| [0027](0027-privacidad-y-cumplimiento.md) | Privacidad y cumplimiento: América y Europa | Propuesto |
| [0028](0028-catalogo-autorizacion-preparado-bd.md) | Permisos, roles y menú detrás de proveedores, preparados para BD | Propuesto |
| [0029](0029-pipeline-specs-en-serie.md) | Pipeline automático de specs en serie | Propuesto |

## Plantilla

```markdown
# NNNN. Título

- **Estado:** Propuesto
- **Fecha:** AAAA-MM-DD

## Contexto
Qué problema o fuerza obliga a decidir.

## Decisión
Qué se decide, en frases concretas.

## Alternativas consideradas
Opción, por qué no.

## Consecuencias
Positivas, negativas, qué queda abierto.

## Camino de escalamiento
Qué cambia al pasar a mediana y gran escala.
```
