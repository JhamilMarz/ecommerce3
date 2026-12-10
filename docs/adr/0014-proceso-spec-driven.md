# 0014. Proceso: de ADR a specs

- **Estado:** Aceptado
- **Fecha:** 2026-12-09

## Contexto

El repositorio tiene flujo spec-driven: `/spec-plan` (capacidad en varias specs pequeñas), `/spec` (una spec), `/spec-audit`, `/spec-run`, agentes `spec-implementer` (no decide nada) y `spec-verifier`.

Verificado en `.claude/skills/spec-plan/SKILL.md`:

- Recibe una **descripción de capacidad**, no un ADR.
- En la fase 1 **sí lee** `docs/adr/README.md` y los ADR relacionados, y prohíbe reabrir decisiones cerradas en un ADR.
- No pregunta lo que los ADR ya responden. Si surge una decisión arquitectónica nueva, propone un ADR.
- Escribe specs deterministas (archivos, tipos, endpoints, códigos), porque el implementador no decide.

## Decisión

- ADR = **por qué**. Spec = **qué y cómo exacto**. Un ADR nunca se implementa directo: siempre pasa por `/spec-plan`.
- No se escriben specs a mano en detalle: `/spec-plan` las redacta a partir de los ADR y el contexto, y solo pregunta los huecos. Mejores ADR = menos preguntas.
- Orden de trabajo:
  1. Cerrar ADR (Propuesto a Aceptado).
  2. **Spec 00 (tooling)**: adaptar skills, agentes y `verify-rules.sh` a ADR 0016 y 0017; escribir hard rules en `CLAUDE.md`; crear `docs/platform/*` y `ROADMAP.md`. No es código de producto.
  3. `/spec-plan` por capacidad, en el orden de abajo.

| Grupo | Capacidad para `/spec-plan` | ADR |
|-------|-----------------------------|-----|
| 1 | Esqueleto: solución, Host, `IModule`, Platform.Abstractions, tests de arquitectura, docker-compose (postgres), health, CI básico | 0001, 0012, 0016, 0019 |
| 2 | Contrato de respuesta, errores y validación | 0010 |
| 3 | Persistencia: base DbContext, DbUp por módulo, convenciones | 0007 |
| 4 | Modo Standalone: auth de desarrollo, ICurrentUser, ITenantContext, filtro de tenant, Platform.Testing | 0002, 0004, 0018 |
| 5 | Permisos y menú, `/api/platform/me` | 0005, 0006 |
| 6 | Products CRUD con tests completos | 0013 |
| 7 | Keycloak: modo Integrated, realm como código, sincronización de roles | 0003 |
| 8 | Outbox y eventos (ProductCreated) | 0008 |
| 9 | Caché | 0009 |
| 10 | Observabilidad, imagen Docker, security workflow | 0011, 0012, 0019 |

## Qué proceso según el cambio

No todo cambio necesita spec. El proceso es proporcional al riesgo:

| Cambio | Proceso |
|--------|---------|
| Docs, typos, configuración sin efecto en comportamiento, subir versión de un paquete (Dependabot) | PR directo, sin spec. CI en verde |
| Bug acotado (un módulo, causa conocida) | `/spec` (una spec corta) con test que reproduce el bug |
| Feature o cambio de comportamiento | `/spec-plan` (capacidad en varias specs pequeñas) |
| Decisión de arquitectura nueva o cambio de una cerrada | ADR primero, luego `/spec-plan ADR NNNN` |

Granularidad:

- ADR = decisión (decenas en la vida del proyecto). Capacidad = grupo del ROADMAP o feature de negocio. Spec = un PR de 3 a 5 pasos. Paso = dentro de la spec.
- **Corte vertical**, nunca por capa: "crear producto" va de endpoint a base de datos con sus tests en una spec.
- Endpoints similares se agrupan en una spec (por ejemplo listar y obtener).
- Cuando un patrón queda fijado en `docs/platform/conventions.md` (por ejemplo CRUD tras el módulo Products), la spec dice "sigue el patrón X" y solo detalla lo distinto.
- Una spec implementada es historia: no se mantiene. La verdad vive en el código y en `MODULE.md`.

## Consecuencias

- Los grupos 1 a 6 no necesitan Keycloak: valida la independencia del modo Standalone.
- `/spec-plan` limita a ~8 specs por sesión: un grupo por sesión.
