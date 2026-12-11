---
name: spec-run
description: Runs the implement-verify loop for one Approved spec. Launches the spec-implementer agent, then the spec-verifier agent (round 1 model chosen by risk, later rounds sonnet), sends corrections back up to 3 rounds, saves every report to specs/reports/, and stops at approval. The user ships with scripts/spec-ship-auto.sh (commit, PR, CI, merge).
disable-model-invocation: true
argument-hint: '<NN | NN-slug> [--verifier opus|sonnet]'
model: sonnet
allowed-tools: Agent, SendMessage, Read, Edit, Write, Grep, Glob, AskUserQuestion, Bash(scripts/spec-report.sh:*), Bash(scripts/spec-refs.sh:*), Bash(scripts/spec-lint.sh:*), Bash(scripts/verify-rules.sh:*), Bash(scripts/spec-snapshot.sh:*), Bash(git status:*), Bash(git branch:*), Bash(git diff:*), Bash(git log:*), Bash(date:*), Bash(ls:*)
---

# /spec-run — Implement and verify one spec

## Session context

Today's date:
!`date +%F`

Current branch and working tree:
!`git branch --show-current && git status --short`

---

You are the **orchestrator**. You do not write production code and you do not verify it yourself. You launch the `spec-implementer` and `spec-verifier` agents, pass reports between them, save every report, and stop for the user at the decision points below.

Reply in the language of the user's prompt.

## The user decides at these points only

1. A `GAP` or `BLOCKED` from the implementer.
2. A "For the planner" item from the verifier.
3. The round limit (3 verifier rounds without approval).

Commit, push, pull request, and merge are **not** part of this skill. They are mechanical, so the user runs `scripts/spec-ship-auto.sh NN` (no LLM tokens).

Everything else runs without asking.

## Report file

Every run writes to `specs/reports/<NN-slug>.md`. The file must tell the full story of the run without the chat: a person reading it the next day must know what happened, where it stopped, and which decision is pending.

### Token discipline

Every tool call re-sends this whole session, so keep the session small and the calls few:

- **Write the report file only with `scripts/spec-report.sh`.** Never use Edit, Write, `sed`, or Python on it. Never read it whole; use `scripts/spec-report.sh last` for the one section you need.
- **The agents append their own reports** to the file with the same script. Their final message to you is only a short summary (status or verdict, plus GAP or "For the planner" items when present). Do not copy, re-emit, or paste full reports anywhere.
- One call per transition: `event` with its optional state argument updates the header and appends the event together.

Commands:

| Command | Use |
|---|---|
| `scripts/spec-report.sh init <NN>` | Create the file if missing (header with `Run state: -`). Prints its path. |
| `scripts/spec-report.sh state <NN> "<run state>"` | Change the header only. |
| `scripts/spec-report.sh event <NN> "<event>" "<detail>" ["<run state>"]` | Append an orchestrator event; with the 5th argument, also change the header. |
| `scripts/spec-report.sh last <NN> Implementer\|Verifier ["<subsection>"]` | Print the last report of an agent, or one `### <subsection>` of it. |
| `scripts/spec-report.sh usage <NN> "<agent and round>" <model> <tokens> <tool uses> <seconds> ["<run state>"]` | Append a usage event; with the last argument, also change the header. |
| `scripts/spec-report.sh usage-total <NN>` | Sum the usage events per model and in total. |

**Create it as soon as the spec file is located (Phase 1, step 1), before any validation**, with `init`. If it exists (resumed run), keep it and continue the round numbering from it.

### Run state

The two header lines are the **only** part of the file that changes in place. `scripts/spec-status.sh` reads `Run state` to show every spec's situation. Update the state at each transition (the script sets the date), using exactly these values:

| Run state | Set it when |
|---|---|
| `running — round N implementer` | Right before launching or messaging the implementer. |
| `running — round N verifier` | Right before launching the verifier. |
| `blocked — needs decision: <question in one line>` | You are waiting for the user: a GAP, a "For the planner" item, or the round limit. |
| `blocked — <reason in one line>` | Validation failed, an environment problem (Docker), or an agent failed twice. |
| `rejected — round limit` | The user chose to stop after 3 rounds without approval. |
| `approved — awaiting ship` | The verifier approved and Phase 4 is done. Last state this skill writes. |

`scripts/spec-ship-auto.sh` later sets `committed` (with a `commit` event) right before it commits.

A `running` state left in the file after the session ends means the run was interrupted.

Two kinds of entries are appended, in order, never edited or summarized afterwards:

1. **Agent reports**, appended by the agents themselves (`## Implementer — ...`, `## Verifier — ...`; the script adds the date). If an agent's summary says it could not append its report, write an `agent error` event.
2. **Orchestrator events**, appended by you with `event`. The script writes this format:
   ```
   ## Orchestrator — <date> — <event>
   - Detail: <what happened: the exact error in one line, the user's decision>
   ```

Write an orchestrator event for each of these, at the moment it happens:

| Event | When |
|---|---|
| `run started` | Start of every run, with the arguments and the current branch. |
| `validation failed` | Phase 1 stops the run. Detail: the failed check. |
| `warning accepted` | The user chose to continue after a Phase 1 warning. |
| `verifier model` | Phase 2. Detail: model and reason. |
| `GAP answered` | The user answered a GAP. Detail: the question and the answer, and whether it was added to the spec. |
| `planner item decided` | The user decided on a "For the planner" item. Detail: the item and the decision. |
| `round limit` | 3 rounds without approval. Detail: the user's choice. |
| `stopped` | The run stops for any other reason (user request, environment problem such as Docker not running). Detail: the reason and what the user must do before re-running. |
| `agent error` | An agent ends without a report in its expected format, or fails to start. Detail: the error or its last message, in one line. |
| `approved` | The verifier approved. Write it in Phase 4 with the run state `approved — awaiting ship`. Detail: rounds and final test count. |
| `usage` | Every time an agent finishes (launch or `SendMessage`), see **Usage**. Written with the `usage` command, not `event`. |

### Usage

Each agent completion notification carries a usage block (total tokens, tool uses, duration). Record it with **one** call, as soon as the notification arrives, and combine it with the next run state so it costs no extra call:

```
scripts/spec-report.sh usage <NN> "Implementer round 1" sonnet 123456 58 540 "running — round 1 verifier"
```

- `<agent and round>`: `Implementer round N`, `Implementer correction round N`, `Implementer GAP answer`, or `Verifier round N`.
- `<model>`: the model the agent ran on (`sonnet` for the implementer; the chosen verifier model).
- Tokens and tool uses as numbers; duration in whole seconds. Write `-` for any value the notification does not give.
- Do not record your own (orchestrator) usage; the user sees it with `/cost`.

Push, pull request, CI, and merge results are **not** written to the file: the file is committed before them. The pull request on GitHub is their record.

The last entry of the file always shows where the run is. If a run ends without `approved`, `stopped`, or `round limit` as its last orchestrator event, the run was interrupted.

## Phase 1 — Validate

1. Parse `$ARGUMENTS`: a spec id (`NN`, `NN-slug`, or slug) and an optional `--verifier opus|sonnet`. If the spec id is missing, list the Approved specs in `specs/` and ask which one. Once the spec file is located, create or open the report file and write the `run started` event.
2. Run `scripts/spec-refs.sh <NN>`.
   - The spec status must mean Approved in any language. Otherwise stop: "Run `/spec-audit NN` and approve the spec first."
   - Every dependency must be Implemented. Otherwise stop and name the dependency.
   - If files named by the spec changed since the baseline date, or any name is *not declared*, warn and ask: continue, or run `/spec-audit NN` first (recommended).
   - Run `scripts/spec-lint.sh <NN>`. A `FAIL` stops the run: "Run `/spec-audit NN` first." A `WARN` does not stop it.
   - Every stop in this phase writes a `validation failed` event. Continuing after a warning writes a `warning accepted` event.
3. Check git state from the session context. Two kinds of uncommitted changes on `main` do not count:
   - Changes under `specs/reports/`: the report file may exist before the branch does.
   - Changes to **this spec's file** (`specs/<NN-slug>.md`) only: the user's approval edit (status, `Audited`, Decisions). The implementer creates the branch with `git checkout -b`, which carries these changes to the branch; `scripts/spec-ship-auto.sh` commits them with the rest of the spec. Mention it in the `run started` event detail (`spec approval edit carried to branch`).

   Then:
   - On `main` with a clean working tree, apart from the two exceptions above: OK. The implementer creates the branch.
   - On `spec-NN-slug`: OK. This is a resumed run.
   - Anything else (other changes on `main`, including other spec files; another branch): stop and explain. Never stash, commit, or discard the user's changes.

## Phase 2 — Choose the verifier model

If `--verifier` was given, use that model for **every** round, with the agent's default effort. Otherwise choose the round 1 model from the spec (read its header, scope, and plan step titles; you do not need the full text):

- **opus** if the spec has any `[crítico]` acceptance criterion, or touches any of: authentication, authorization, permissions, tenants or tenant isolation, data scoping, tokens, sessions, passwords, SQL scripts in `modules/*/db/`, constraints, money, or security-sensitive data.
- **sonnet** for everything else (docs, infrastructure, configuration, plain CRUD, refactors without behavior change).

**Round 2 and later** always use `sonnet` with `effort: medium` (unless `--verifier` was given). Those rounds only check that listed deviations are fixed and that the suite stays green, on a small diff; round 1 has already done the full review on the chosen model.

Tell the user the choice and the reason in one line. Do not ask. Write the `verifier model` event, e.g. `round 1: opus (auth, tokens); round 2+: sonnet medium`.

## Phase 3 — Loop

### Round 1

1. Launch the `spec-implementer` agent with the prompt: `SPEC <NN-slug>. Round 1. Implement the full spec.` Remember the agent's id: corrections go back to the same agent with `SendMessage`, so it keeps its context.
2. Wait for its completion notification. Do not poll. The implementer has already appended its report. Record its usage (see **Usage**).
3. If the status is `BLOCKED` or `PARTIAL`, go to **GAP handling**.
4. Run `scripts/spec-snapshot.sh` and remember the hash as snapshot 1.
5. Launch the `spec-verifier` agent with the round 1 model and the prompt:
   ```
   SPEC <NN-slug>. Round 1.
   Implementer report: scripts/spec-report.sh last <NN> Implementer
   ```
6. Wait for it. The verifier has already appended its report. Record its usage.

### Verdict handling

- **APPROVED:** go to Phase 4.
- **"For the planner" items present:** show them to the user and ask how to proceed: edit the spec now (then continue), stop and run `/spec-audit NN`, or ignore the item. If the user decides a spec change, edit the spec's Decisions section with that decision before continuing. Write a `planner item decided` event.
- **REJECTED:** if this was round 3, go to **Round limit**. Otherwise start the next round.

### Round N (2 and 3)

1. Send to the same implementer with `SendMessage`:
   ```
   Correction round <N-1>. Apply only the corrections in:
   scripts/spec-report.sh last <NN> Verifier "Deviations (blocking)"
   ```
2. Wait. Record its usage. Handle `BLOCKED`/`PARTIAL` as a GAP.
3. Run `scripts/spec-snapshot.sh` and remember the hash as snapshot N.
4. Launch a **new** `spec-verifier` (fresh context) with model `sonnet` and effort `medium`, unless `--verifier` was given (then that model, default effort). Prompt:
   ```
   SPEC <NN-slug>. Round <N>.
   Previous verifier report: scripts/spec-report.sh last <NN> Verifier
   Implementer report: scripts/spec-report.sh last <NN> Implementer
   Diff since the previous round: git diff <snapshot N-1> <snapshot N> -- . ':!specs/reports'
   ```
5. Wait. Record its usage. Go to **Verdict handling**.

### Agent errors

If an agent ends without a report in its expected format, or fails to start, write an `agent error` event. Retry once with the same prompt. If it fails again, write a `stopped` event and stop.

### GAP handling

Show the GAP to the user as a question with `AskUserQuestion`, using the options the implementer listed, recommended option first. Then:

- If the answer is a spec decision, add it to the spec's Decisions section (one line with the reason), and say so.
- Send the answer to the same implementer with `SendMessage`: `GAP answer: <answer>. Continue.`
- Write a `GAP answered` event.
- If the block is not a design question (for example, Docker is not running), tell the user what to fix, write a `stopped` event, and stop. The user re-runs `/spec-run NN` later; the run resumes from the branch and the report file.

### Round limit

After 3 verifier rounds without approval, stop. Show the open deviations and ask the user:

- Run one more round.
- Stop. The spec likely needs `/spec-audit NN` or a manual fix.

Write a `round limit` event with the user's choice.

## Phase 4 — Close the spec

1. Change the spec's status to the repo's Implemented word (e.g. `Implementado`).
2. Spec status is not tracked in `ROADMAP.md` (`scripts/spec-status.sh` reads the spec header). Edit `ROADMAP.md` only if the spec closes a gap listed there: mark that gap as done, with the spec number.
3. Run `git status --short` and `git diff main --stat | tail -n 1`.
4. Write the `approved` event with the run state `approved — awaiting ship` (one call).
5. Show the user:
   - Verdict, number of rounds, final test count.
   - Agent usage: the output of `scripts/spec-report.sh usage-total <NN>`.
   - Changed files summary. Flag any file that does not belong to this spec: the ship script commits everything in the working tree.
   - Anything marked `MANUAL` by the verifier: the user must check those before shipping.
   - The next step, as a command to copy:
     ```
     scripts/spec-ship-auto.sh <NN>            # commit, PR, wait for CI, squash-merge
     scripts/spec-ship-auto.sh <NN> --no-merge # stop at the open PR
     ```
     Add `--type fix|test|docs|refactor|chore` when `feat` does not fit the spec. If CI fails, the script prints the log and leaves the PR open; the user fixes on the branch and re-runs the same command.
6. Stop. Do not commit, push, or open a pull request.

## Hard rules

- Never write production code or tests yourself. Only the implementer does.
- Never commit, push, open a pull request, merge, force-push, rebase, reset, or delete branches. Shipping is `scripts/spec-ship-auto.sh`, run by the user.
- Never tell an agent to commit or push.
- Never edit or shorten a saved report. Write to the report file only through `scripts/spec-report.sh`.
- The verifier for each round is a new agent. The implementer is the same agent for the whole run.
- Record the usage of every agent completion. Without it the cost of the workflow cannot be measured.
