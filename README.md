# Ecommerce3

Backend de ecommerce multitenant: monolito modular en .NET 10, PostgreSQL, Keycloak, preparado para separarse en servicios.

- Arquitectura y decisiones: [`docs/adr/`](docs/adr/README.md)
- Orden de trabajo: [`ROADMAP.md`](ROADMAP.md)
- Reglas para agentes y desarrolladores: [`CLAUDE.md`](CLAUDE.md)
- Licencia: todos los derechos reservados ([`LICENSE`](LICENSE))

## Flujo de trabajo spec-driven

Todo cambio pasa por documentos antes que por código. Cada nivel responde una pregunta distinta:

| Nivel | Pregunta | Dónde |
|-------|----------|-------|
| ADR | ¿Por qué? | `docs/adr/` |
| Capacidad | ¿Qué bloque se construye ahora? | `ROADMAP.md` (grupos) |
| Spec | ¿Qué y cómo exacto? (un PR) | `specs/NN-slug.md` |
| Contexto vivo | ¿Cómo es hoy? | `docs/platform/`, `modules/<Module>/MODULE.md` |

### ¿Qué proceso usar?

| Cambio | Proceso |
|--------|---------|
| Docs, typos, configuración, subir versión de paquete | PR directo, sin spec |
| Bug acotado | `/spec` (una spec) |
| Feature o cambio de comportamiento | `/spec-plan` (varias specs pequeñas) |
| Decisión de arquitectura nueva | ADR primero (`Propuesto`, luego `Aceptado`), después `/spec-plan ADR NNNN` |

### Orden de uso

```
ADR Aceptado
   │
   ▼
1. /spec-plan ──► specs en Borrador (specs/NN-*.md)
   │
   ▼
2. Leer cada spec  ──►  (opcional) /spec-audit NN  ──►  cambiar Status a Aprobado
   │
   ▼
3. /spec-run NN ──► implementer + verifier, hasta "approved — awaiting ship"
   │
   ▼
4. scripts/spec-ship-auto.sh NN ──► commit, PR, CI, merge
   │
   ▼
5. Siguiente spec del grupo (volver a 2), o siguiente grupo (volver a 1)
```

Reglas del flujo:

- `/spec-plan` solo escribe specs; nunca código. Pide aprobar la división en specs antes de escribirlas.
- Solo tú cambias una spec a `Aprobado`. Ningún comando lo hace.
- `/spec-run` necesita la spec `Aprobado`, sus dependencias `Implementado` y el árbol de trabajo limpio en `main`.
- Una spec = una rama `spec-NN-slug` = un PR.

### 1. `/spec-plan`: planificar una capacidad

Lee `CLAUDE.md`, `ROADMAP.md`, los ADR y el contexto; hace preguntas solo sobre lo que los ADR no deciden; propone la división en specs y las escribe en `Borrador`.

| Forma | Ejemplo | Uso |
|-------|---------|-----|
| Grupo del roadmap | `/spec-plan grupo 1` | **Recomendado.** Toma la capacidad y sus ADR de la tabla de `ROADMAP.md` |
| Grupo acotado | `/spec-plan grupo 2 sin validación` | Las palabras extra reducen el alcance |
| Uno o varios ADR | `/spec-plan ADR 0010` · `/spec-plan ADR 0007, 0016` | Implementar las decisiones de esos ADR |
| ADR acotado | `/spec-plan ADR 0008 solo outbox` | Solo una parte del ADR |
| Descripción libre | `/spec-plan "listado de productos con filtros por precio"` | Feature de negocio; busca los ADR relacionados |
| Rediseño | `/spec-plan "redesign of SPEC 07"` | Rehacer una spec existente |

Qué esperar:

1. Bloques de 3 a 5 preguntas (opciones con recomendación).
2. Tabla de división en specs + tabla de cobertura de decisiones de los ADR. Respondes si queda así.
3. Archivos `specs/NN-slug.md` en `Borrador`, con encabezado `ADR` y `Context`.

Si un ADR fuente está `Propuesto`, se detiene: acéptalo primero. Máximo ~8 specs por sesión; el resto queda en `ROADMAP.md`.

### 2. `/spec-audit`: revisar una spec antes de aprobarla

Útil cuando la spec se escribió hace días y el código cambió, o antes de aprobar una spec de riesgo.

```
/spec-audit 03
/spec-audit 03-result-and-problem-details
```

Revisa dependencias, nombres que ya no existen, pasos ambiguos, criterios sin clase de riesgo o sin test, hard rules y que sus ADR sigan `Aceptado`. Aplica los arreglos factuales, te pregunta las decisiones y deja la spec lista para que la apruebes.

### 3. `/spec-run`: implementar y verificar una spec

```
/spec-run 03
/spec-run 03 --verifier opus     # forzar el modelo del verificador
```

1. El `spec-implementer` crea la rama `spec-03-...` e implementa la spec con sus tests.
2. El `spec-verifier` audita (build, tests, `scripts/verify-rules.sh`, criterios). Hasta 3 rondas de corrección.
3. Solo te pregunta ante un GAP (la spec no decide algo), un problema de la spec, o el límite de rondas.
4. Termina con la spec en `Implementado` y el estado `approved — awaiting ship`. No hace commit.

El reporte completo de la ejecución queda en `specs/reports/NN-slug.md`.

### 4. Publicar

```
scripts/spec-ship-auto.sh 03              # commit, PR, espera CI, squash-merge
scripts/spec-ship-auto.sh 03 --no-merge   # se detiene con el PR abierto
scripts/spec-ship-auto.sh 03 --type fix   # si no es feat (fix|test|docs|refactor|chore)
```

### Herramientas de apoyo

```
scripts/spec-status.sh          # estado de todas las specs (estado, dependencias, ejecución)
scripts/spec-status.sh --pr     # + estado de los PR en GitHub
scripts/spec-refs.sh 03         # chequeo mecánico de una spec contra el código
scripts/spec-usage.sh           # tokens usados por spec
scripts/verify-rules.sh         # hard rules sobre los cambios de la rama actual
```

### Ejemplo completo: grupo 1

```
/spec-plan grupo 1                    # escribe, por ejemplo, specs 01 a 04 en Borrador
# leer specs/01-*.md, cambiar Status a Aprobado
/spec-run 01
scripts/spec-ship-auto.sh 01
# repetir con 02, 03, 04 (aprobar cada una antes de su /spec-run)
/spec-plan grupo 2
```

# Pipeline en Python

scripts/spec_pipeline.py run 06-10 [--parallel 2] [--budget-usd 15]
scripts/spec_pipeline.py status
scripts/spec_pipeline.py resume