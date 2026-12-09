# 0017. Estructura de contexto para personas y agentes

- **Estado:** Propuesto
- **Fecha:** 2026-12-09

## Contexto

Las skills de specs vienen de un template de otro proyecto y esperan documentos globales: `ContextBD.md` (todo el esquema), `ContextOCID.md` (auth), `Notes/ApiI18nContract.md` (todos los códigos de error), `Notes/Testing.md`, `ContextRuleEstructure.md`. Problemas:

- Los documentos globales crecen con cada módulo. El agente lee mucho texto que no usa.
- Un módulo copiado de otro repositorio no trae su parte de esos documentos (choca con ADR 0016).
- Nombres poco claros (`ContextOCID`).

## Decisión

Contexto en tres niveles, del más estable al más local:

| Nivel | Archivo | Contenido | Quién lo lee |
|-------|---------|-----------|--------------|
| Reglas | `CLAUDE.md` (corto, < 150 líneas) | Hard rules verificables, mapa de documentos, comandos | Siempre |
| Decisiones | `docs/adr/` | Por qué | Al planificar |
| Plataforma | `docs/platform/identity-tenancy.md` | Keycloak, claims, tenants, permisos, menú, modos | Specs que tocan auth |
| | `docs/platform/conventions.md` | Estructura, nombres, patrones de endpoint y handler | Siempre al implementar |
| | `docs/platform/api-contract.md` | Respuesta, ProblemDetails, paginación, códigos de plataforma | Specs con endpoints |
| | `docs/platform/testing.md` | Cómo y dónde testear | Siempre al implementar |
| Módulo | `modules/<M>/MODULE.md` | Propósito, límites, esquema (tablas), permisos y roles, menú, endpoints, códigos de error, eventos publicados y consumidos | Solo si la spec toca ese módulo |
| Plan | `ROADMAP.md` | Orden y huecos | Al planificar |

Reglas:

- Un cambio de esquema actualiza `MODULE.md` del módulo en el mismo paso (reemplaza a `ContextBD.md`).
- Un código de error nuevo se documenta en `MODULE.md` (reemplaza a `Notes/ApiI18nContract.md`). El catálogo completo para el frontend se genera con un script que une los `MODULE.md`.
- Cada spec lista en su encabezado los documentos de contexto que necesita. El implementador lee solo esos.

## Consecuencias

- Positivo: el agente carga `CLAUDE.md` + 1–2 docs de plataforma + 1 `MODULE.md`, no todo el proyecto.
- Positivo: el contexto viaja con el módulo.
- **Trabajo requerido** (antes de la primera spec, sin código de producto): adaptar `spec`, `spec-plan`, `spec-audit`, `spec-run`, agentes `spec-implementer` y `spec-verifier`, y `scripts/verify-rules.sh` a estas rutas. Crear `scripts/spec-status.sh` y demás scripts que las skills referencian y no existen.
- Nota: `spec` y `spec-impl` están fijados en `skills-lock.json` (upstream `Klerith/fernando-skills`). Modificarlos localmente diverge del upstream; actualizar el lock o dejar de seguirlo.
