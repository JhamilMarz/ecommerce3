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
| [0002](0002-plataforma-heredada.md) | Plataforma heredada y modos Standalone / Integrated | Propuesto |
| [0003](0003-proveedor-identidad.md) | Proveedor de identidad: Keycloak (OIDC) | Propuesto |
| [0004](0004-multitenancy-logico.md) | Multitenancy con aislamiento lógico | Aceptado |
| [0005](0005-permisos-y-roles.md) | Modelo de permisos y roles | Propuesto |
| [0006](0006-menu.md) | Menú declarado por módulo y filtrado por permisos | Propuesto |
| [0007](0007-persistencia.md) | PostgreSQL, schema por módulo y scripts SQL versionados | Propuesto |
| [0008](0008-comunicacion-entre-modulos.md) | Comunicación entre módulos: contratos, eventos y outbox | Propuesto |
| [0009](0009-cache.md) | Caché con HybridCache, Redis opcional | Propuesto |
| [0010](0010-contrato-respuesta-errores.md) | Contrato de respuesta y errores | Propuesto |
| [0011](0011-observabilidad.md) | Observabilidad con OpenTelemetry | Propuesto |
| [0012](0012-despliegue.md) | Docker, volúmenes y despliegue | Propuesto |
| [0013](0013-modulo-prueba-productos.md) | Módulo de prueba "Productos" (walking skeleton) | Aceptado |
| [0014](0014-proceso-spec-driven.md) | Proceso: de ADR a specs | Propuesto |
| [0015](0015-politica-dependencias.md) | Política de dependencias y licencias | Propuesto |
| [0016](0016-modulos-portables.md) | Módulos portables y estructura del repositorio | Propuesto |
| [0017](0017-estructura-contexto.md) | Estructura de contexto para personas y agentes | Propuesto |
| [0018](0018-estrategia-tests.md) | Estrategia de tests | Propuesto |
| [0019](0019-ci-github-actions.md) | CI/CD con GitHub Actions | Propuesto |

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
