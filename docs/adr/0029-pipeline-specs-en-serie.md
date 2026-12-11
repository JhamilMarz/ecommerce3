# 0029. Pipeline automático de specs en serie

- **Estado:** Propuesto
- **Fecha:** 2026-12-11

## Contexto

ADR 0014 fija el flujo spec-driven: `/spec-plan`, `/spec-audit`, `/spec-run`, `scripts/spec-ship-auto.sh`. Con ese flujo, cada spec pide intervención humana en varios puntos: aprobarla, auditarla, responder los GAP del implementador, decidir sobre los items para el planificador, el límite de rondas y publicarla. Implementar un grupo de 5 specs exige estar presente durante horas.

Además, `/spec-run` es una skill: un LLM (el orquestador) hace un trabajo casi todo mecánico (validar, elegir modelo, escribir eventos, contar rondas) y reenvía su contexto completo en cada llamada.

Las causas de las paradas son conocidas:

- **Specs desactualizadas o vagas.** El código cambia entre que se escribe la spec y se implementa, sobre todo por las specs hermanas del grupo.
- **Huecos menores tratados como decisiones.** Un nombre privado o el nombre de un test detienen al implementador igual que un código de error.
- **Criterios que solo una persona puede comprobar** (`[manual]`).

## Decisión

### Specs mejor definidas antes de implementar

- **Huecos menores** (`docs/platform/conventions.md`): el implementador decide por convención lo que no afecta a contratos, datos ni seguridad, y lo registra como `ASSUMED`. El verificador revisa cada `ASSUMED`. Lo bloqueante sigue siendo GAP.
- **`## Nombres nuevos`** en cada spec: lo que crea (`Crea`) y lo que menciona sin crear (`Externos`). `scripts/spec-refs.sh` distingue los nombres declarados (esperados, también los de dependencias) de los no declarados (hallazgo real).
- **`scripts/spec-lint.sh`**: forma de la spec (3 a 5 pasos, objetivo de una oración, pasos con nombres concretos, sin palabras vagas, etiquetas de criterios, tamaño). `/spec-plan` no termina con un FAIL.
- **`` [cmd] `<comando>` ``**: criterio que se comprueba con un comando (salida 0 = cumple). Sustituye a `[manual]` en infraestructura (`docs/platform/testing.md`).

### Orquestador programático

`scripts/spec_pipeline_serie.py` (Python, solo biblioteca estándar) implementa en serie una lista de specs `Aprobado`. Lanza los agentes con `claude -p --agent ... --output-format json`. El orquestador no gasta tokens. Por cada spec:

1. **Preflight** (scripts): estado `Aprobado`, dependencias `Implementado`, `spec-lint.sh` sin FAIL, `spec-refs.sh`, Docker.
2. **Auto-auditoría** solo si `spec-refs.sh` marca nombres no declarados o archivos cambiados: agente `spec-auditor`, sin usuario. Aplica correcciones de hechos y devuelve las decisiones en JSON. Si queda una decisión, la spec se aparta.
3. **`spec-implementer`**. La sesión se conserva (`--resume`) para las correcciones.
4. **Gate determinista**: build, tests, `verify-rules.sh` y criterios `[cmd]`. Si falla, el error vuelve al implementador sin lanzar el verificador (hasta 2 veces).
5. **`spec-verifier`**: recibe el resultado del gate con el hash del árbol y no repite build ni tests si el árbol es el mismo. Modelo de la ronda 1 por riesgo (`[crítico]` o palabras de riesgo en el objetivo o los títulos de los pasos: opus; si no, sonnet). Rondas 2 y siguientes: sonnet con esfuerzo medio. Máximo 3 rondas.
6. **Publicación** con `scripts/spec-ship-auto.sh --yes --quiet`: commit, PR, CI y squash-merge. Si el CI falla, un intento de corrección automática.

### Merge según el riesgo

- Spec sin riesgo: merge automático con CI en verde.
- Spec de riesgo (la misma regla que elige opus): el PR queda abierto para revisión humana (`--merge-critical` lo cambia). Las specs que dependen de ella esperan al merge.

### Decisiones humanas en lote

- La persona aprueba el grupo entero y hace commit de la aprobación en `main` antes de lanzar el pipeline. Solo la persona cambia una spec a `Aprobado`.
- Una spec que necesita una decisión queda **apartada** en `.pipeline/pending.md`, con la pregunta y cómo seguir. El pipeline sigue con las specs que no dependen de ella mientras `main` esté limpio. Se detiene cuando la spec apartada deja trabajo en su rama.
- Las respuestas se dan con `spec_pipeline_serie.py answer NN "<texto>"`, y el pipeline se reanuda con `resume`.

### Costo

- `--budget-usd` limita el costo estimado por spec (`total_cost_usd` de `claude -p`). Al agotarse, la spec se aparta.
- El costo y los tokens de cada agente quedan en `specs/reports/<NN-slug>.md` (`scripts/spec-usage.sh`).
- El tope se fija tras medir las primeras corridas: aproximadamente 2 veces la mediana por spec.

### Diferido

- **Paralelismo**: varias specs independientes a la vez, cada una en su worktree (`claude -w`), con merges uno a uno. Requiere aislar el PostgreSQL de los tests (Testcontainers por proceso) y una cola de merge. Se decide en otro ADR cuando el pipeline en serie esté medido.
- **Auto-merge nativo de GitHub** (`gh pr merge --auto`), cuando la protección de `main` y el check `ci` estén configurados (ADR 0019).

## Alternativas consideradas

- **Solo la skill `/spec-run`.** Se mantiene para el uso interactivo, una spec a la vez. Como orquestador de lotes cuesta tokens en cada transición y depende de que el LLM siga el protocolo.
- **Claude Agent SDK en Python.** Da más control (hooks, mensajes tipados), pero exige más código. `claude -p` reutiliza los agentes y la configuración del repositorio tal cual. Se puede migrar más adelante si hace falta.
- **GitHub Actions con Claude Code por spec.** Corre en la nube, pero en un repositorio público exige cuidar secretos y costos, y los tests con Docker y la depuración son más lentos.

## Consecuencias

- Las intervenciones humanas se reducen a: planificar el grupo y aprobarlo, responder en lote las decisiones apartadas, y revisar los PR de las specs de riesgo.
- Las specs deben pasar `spec-lint.sh` y tener `## Nombres nuevos`. Las escritas antes de este ADR se adaptan (SPEC 01 a 05 ya lo están).
- El pipeline hace commit, push y merge sin preguntar, dentro de las reglas de `scripts/spec-ship-auto.sh`. El historial queda en los PR y en `specs/reports/`.
- Los agentes corren con `--permission-mode acceptEdits` y una lista cerrada de comandos permitidos. Nunca con `bypassPermissions`.
- El estado local vive en `.pipeline/` (ignorado por git).
