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

### Dos formas de implementar

| Modo | Cuándo | Cómo |
|------|--------|------|
| **Automático** (recomendado) | Un grupo de specs aprobadas. Decides en lote, no en el momento | `scripts/spec_pipeline_serie.py run 06-10` |
| **Interactivo** | Una spec, quieres responder cada pregunta al instante | `/spec-run 06`, luego `scripts/spec-ship-auto.sh 06` |

Los dos usan los mismos agentes (`spec-implementer`, `spec-verifier`), las mismas reglas y el mismo reporte en `specs/reports/`. Detalle y motivos: ADR 0029.

### Orden de uso

```
ADR Aceptado
   │
   ▼
1. /spec-plan grupo N ──► specs en Borrador, ya pasan spec-lint y spec-refs
   │
   ▼
2. Leer las specs ──► (opcional) /spec-audit NN ──► Status: Aprobado en todas ──► commit en main
   │
   ▼
3. scripts/spec_pipeline_serie.py run NN-MM
   │   por spec: preflight ► auto-audit (si hace falta) ► implementer ► gate ► verifier ► PR + CI + merge
   │
   ├── todo hecho ──────────────► siguiente grupo (volver a 1)
   │
   └── specs apartadas ──► .pipeline/pending.md
                              │
                              ▼
                     answer NN "..." / editar la spec / merge del PR de riesgo
                              │
                              ▼
                     scripts/spec_pipeline_serie.py resume
```

Reglas del flujo:

- `/spec-plan` solo escribe specs; nunca código. Pide aprobar la división en specs antes de escribirlas.
- Solo tú cambias una spec a `Aprobado`. Ningún comando lo hace.
- Una spec = una rama `spec-NN-slug` = un PR.
- El pipeline y `/spec-run` necesitan la spec `Aprobado`, sus dependencias `Implementado` y `main` limpio.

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
3. Archivos `specs/NN-slug.md` en `Borrador`, con encabezado `ADR` y `Context`, sección `## Nombres nuevos`, y sin `FAIL` en `scripts/spec-lint.sh`.

Si un ADR fuente está `Propuesto`, se detiene: acéptalo primero. Máximo ~8 specs por sesión; el resto queda en `ROADMAP.md`.

### 2. Revisar y aprobar

```
scripts/spec-lint.sh 06-10      # forma: 3-5 pasos, objetivo de una oración, sin palabras vagas, criterios, tamaño
scripts/spec-refs.sh 06         # contra el código: dependencias, archivos cambiados, nombres no declarados
/spec-audit 06                  # opcional: revisión con preguntas, aplica arreglos factuales
```

Después cambia `Status` a `Aprobado` en cada spec del grupo y haz commit en `main`. El pipeline no arranca con cambios sin commit en `main`.

Una spec lista para el pipeline cumple tres cosas, que `/spec-plan` ya produce:

| Qué | Para qué |
|-----|----------|
| `## Nombres nuevos` (`Crea`, `Externos`) | `spec-refs.sh` sabe qué nombres faltan a propósito; si nada falta sin declarar, no hace falta auditar |
| Decisiones bloqueantes cerradas (`docs/platform/conventions.md`, "Huecos menores") | El implementador decide solo lo menor (nombres privados, nombres de tests, datos de test) y lo anota como `ASSUMED` |
| Criterios `[test]` o `` [cmd] `<comando>` `` | El pipeline los comprueba sin una persona. `[manual]` solo si ningún comando lo prueba (`docs/platform/testing.md`) |

### 3. Pipeline automático: `scripts/spec_pipeline_serie.py`

```
scripts/spec_pipeline_serie.py run 06-10                  # también: run 06 07 08
scripts/spec_pipeline_serie.py run 06-10 --dry-run        # solo preflight: qué correría, 0 tokens
scripts/spec_pipeline_serie.py status                     # estado y decisiones pendientes
scripts/spec_pipeline_serie.py answer 07 "usar 409 y Products.SkuDuplicated"
scripts/spec_pipeline_serie.py resume                     # sigue donde quedó (hace pull de main antes)
scripts/spec_pipeline_serie.py reset 07                   # olvida el estado de una spec
```

Por cada spec, en orden:

| Paso | Quién | Tokens |
|------|-------|--------|
| Preflight: estado, dependencias, `spec-lint.sh`, `spec-refs.sh`, Docker | script | 0 |
| Auto-auditoría, solo si `spec-refs.sh` marca nombres no declarados o archivos cambiados | agente `spec-auditor` | sí |
| Implementación en la rama `spec-NN-slug` | agente `spec-implementer` | sí |
| Gate: build, tests, `verify-rules.sh`, criterios `[cmd]`. Si falla, vuelve al implementador sin pasar por el verificador | script | 0 |
| Verificación de criterios, reglas `[review]` y `ASSUMED`; reutiliza el resultado del gate. Hasta 3 rondas | agente `spec-verifier` | sí |
| Commit, PR, CI y merge (`spec-ship-auto.sh --yes --quiet`). Si el CI falla, un intento de corrección | script | 0 |

**Merge según el riesgo.** Una spec con criterios `[crítico]`, o con auth, permisos, tenant, tokens, SQL de módulos o dinero en su objetivo o en los títulos de sus pasos, deja el PR abierto para que lo revises. Las demás hacen merge solas con el CI en verde. `--merge-critical` hace merge también de las de riesgo.

**Specs apartadas.** Cuando una spec necesita una decisión, el pipeline la aparta y escribe en `.pipeline/pending.md` la pregunta y cómo seguir:

| Motivo | Qué haces |
|--------|-----------|
| No está `Aprobado`, `spec-lint` con FAIL, la auto-auditoría pide una decisión | Corriges la spec (o `/spec-audit NN`), commit en `main`, `resume` |
| GAP del implementador, item para el planificador | `answer NN "<respuesta>"`, luego `resume` |
| Límite de rondas | `answer NN "<nota>"` para una ronda más, o arreglas a mano en la rama; luego `resume` |
| PR de una spec de riesgo abierto | Revisas y haces merge en GitHub; luego `resume` |
| Gate o CI que no se corrigen solos | Arreglas en la rama `spec-NN-slug`; luego `resume` |

Si la spec apartada no dejó trabajo en su rama (por ejemplo, falló el preflight), el pipeline sigue con las specs que no dependen de ella. Si dejó trabajo, se detiene: es en serie.

**Opciones** de `run` y `resume`:

| Opción | Uso |
|--------|-----|
| `--budget-usd X` | Tope de costo estimado por spec. Al agotarse, la aparta. Fíjalo tras medir 2 o 3 corridas (≈ 2 veces la mediana) |
| `--max-rounds N` | Rondas del verificador por spec (por defecto 3) |
| `--verifier opus\|sonnet` | Fuerza el modelo del verificador en todas las rondas |
| `--merge-critical` | Merge automático también de las specs de riesgo |
| `--permission-mode M` | Modo de permisos de los agentes (por defecto `acceptEdits` con una lista cerrada de comandos) |
| `--timeout-min N` | Límite por llamada a un agente (por defecto 60) |
| `--dry-run` | Solo preflight |

**Archivos.** `.pipeline/` (ignorado por git): `state.json`, `pending.md`, `pipeline.log`, logs de CI. `specs/reports/<NN-slug>.md`: reporte de cada spec, con el uso de tokens de cada agente; se publica con la spec.

**Requisitos.** `claude` (Claude Code CLI), `gh` autenticado, Docker en marcha si la spec tiene tests o criterios `[cmd]` con Docker.

### 3b. Modo interactivo: `/spec-run`

```
/spec-run 03
/spec-run 03 --verifier opus     # forzar el modelo del verificador
```

1. El `spec-implementer` crea la rama `spec-03-...` e implementa la spec con sus tests.
2. El `spec-verifier` audita (build, tests, `scripts/verify-rules.sh`, criterios). Hasta 3 rondas de corrección.
3. Te pregunta en el momento ante un GAP, un problema de la spec o el límite de rondas.
4. Termina con la spec en `Implementado` y el estado `approved — awaiting ship`. No hace commit.

Después publica:

```
scripts/spec-ship-auto.sh 03              # commit, PR, espera CI, squash-merge
scripts/spec-ship-auto.sh 03 --no-merge   # se detiene con el PR abierto
scripts/spec-ship-auto.sh 03 --type fix   # si no es feat (fix|test|docs|refactor|chore)
```

### Herramientas de apoyo

```
scripts/spec-status.sh          # estado de todas las specs (estado, dependencias, ejecución)
scripts/spec-status.sh --pr     # + estado de los PR en GitHub
scripts/spec-lint.sh 03         # forma de una spec (o un rango: 01-05)
scripts/spec-refs.sh 03         # chequeo mecánico de una spec contra el código
scripts/spec-usage.sh           # tokens usados por spec
scripts/verify-rules.sh         # hard rules sobre los cambios de la rama actual
```

### Ejemplo completo: grupo 1

```
/spec-plan grupo 1                              # escribe specs 01 a 05 en Borrador
scripts/spec-lint.sh 01-05                      # sin FAIL
# leer specs/01..05, cambiar Status a Aprobado, commit en main
scripts/spec_pipeline_serie.py run 01-05 --dry-run
scripts/spec_pipeline_serie.py run 01-05
scripts/spec_pipeline_serie.py status           # si algo quedó apartado
scripts/spec_pipeline_serie.py answer 03 "..."  # responder
scripts/spec_pipeline_serie.py resume
/spec-plan grupo 2
```


# Diferencia entre /spec-run y .py
Algo que /spec-run hace y el pipeline no: marcar en ROADMAP.md el hueco que cierra un spec. Esa edición necesita juicio, así que queda manual.