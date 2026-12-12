#!/usr/bin/env python3
"""Serial spec pipeline: implements Approved specs one after another without a person in the loop.

For each spec, in order: preflight (scripts, 0 tokens), auto-audit only when spec-refs flags
something, spec-implementer, deterministic gate (build, tests, verify-rules, [cmd] criteria),
spec-verifier, then scripts/spec-ship-auto.sh (commit, PR, CI, merge). A spec that needs a human
decision is parked; the pipeline continues with the specs that do not depend on it while main is
clean, and stops when a parked spec leaves work on its branch. ADR 0029.

Usage:
  scripts/spec_pipeline_serie.py run 06-10 [options]     run these specs (also: 06 07 08)
  scripts/spec_pipeline_serie.py resume [options]        continue the last run (pulls main first)
  scripts/spec_pipeline_serie.py status                  state of the last run and pending decisions
  scripts/spec_pipeline_serie.py answer 07 "<text>"      answer a parked spec (GAP, planner item)
  scripts/spec_pipeline_serie.py reset 07                forget a spec's state (it restarts from preflight)

Options (run, resume):
  --budget-usd X         per-spec cap on the estimated cost (claude -p total_cost_usd); park when spent
  --max-rounds N         verifier rounds per spec (default 3)
  --verifier MODEL       force the verifier model for every round (opus|sonnet)
  --merge-critical       also auto-merge specs with [crítico] criteria (default: leave their PR open)
  --permission-mode M    for the agents (default acceptEdits, with the allowlist below)
  --timeout-min N        per agent call (default 60)
  --dry-run              preflight only: show what would run, spend no tokens

Files: .pipeline/state.json (state), .pipeline/pending.md (decisions waiting for you),
.pipeline/pipeline.log (log), specs/reports/<NN-slug>.md (per-spec report, committed with the spec).
Requires: claude CLI, gh (authenticated), Docker running when the spec has tests or docker [cmd].
"""
from __future__ import annotations

import argparse
import datetime as dt
import json
import re
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(subprocess.run(["git", "rev-parse", "--show-toplevel"], capture_output=True, text=True,
                           check=True).stdout.strip())
PIPE = ROOT / ".pipeline"
STATE_FILE = PIPE / "state.json"
PENDING_FILE = PIPE / "pending.md"
LOG_FILE = PIPE / "pipeline.log"

APPROVED = {"Aprobado", "Approved"}
IMPLEMENTED = {"Implementado", "Implemented"}
# Same rule as /spec-run Phase 2: round-1 verifier on opus for risky specs.
RISK = re.compile(r"\[crítico\]|autentic|authentic|autoriz|authoriz|permis|tenant|token|sesi[oó]n|session|"
                  r"password|contraseña|modules/[^/]+/db/|constraint|dinero|money|sensible|sensitive", re.I)
ALLOWED_TOOLS = [
    "Read", "Grep", "Glob", "Edit", "Write",
    "Bash(dotnet *)", "Bash(scripts/*)", "Bash(docker compose *)", "Bash(docker info*)",
    "Bash(git status*)", "Bash(git diff*)", "Bash(git log*)", "Bash(git branch*)", "Bash(git checkout*)",
    "Bash(git rev-parse*)", "Bash(git ls-files*)", "Bash(git grep*)", "Bash(git show*)",
    "Bash(ls *)", "Bash(cat *)", "Bash(grep *)", "Bash(find *)", "Bash(head *)", "Bash(tail *)",
    "Bash(wc *)", "Bash(mkdir *)", "Bash(date*)",
]
AUDIT_SCHEMA = {
    "type": "object",
    "required": ["verdict", "fixes", "decisions", "lint", "not_declared"],
    "properties": {
        "verdict": {"enum": ["ready", "needs_decision"]},
        "fixes": {"type": "array", "items": {"type": "string"}},
        "decisions": {"type": "array", "items": {"type": "object"}},
        "lint": {"type": "string"},
        "not_declared": {"type": "integer"},
    },
}


class Stop(Exception):
    """Stop the whole run (work left on a branch, or an environment problem)."""


# ---------------------------------------------------------------- helpers

def log(msg: str) -> None:
    line = f"[{dt.datetime.now():%H:%M:%S}] {msg}"
    print(line, flush=True)
    PIPE.mkdir(exist_ok=True)
    with LOG_FILE.open("a") as f:
        f.write(line + "\n")


def sh(cmd: str | list[str], timeout: int | None = None) -> subprocess.CompletedProcess:
    return subprocess.run(cmd, cwd=ROOT, shell=isinstance(cmd, str), capture_output=True, text=True,
                          timeout=timeout)


def report(*args: str) -> str:
    return sh(["scripts/spec-report.sh", *args]).stdout


def spec_file(nn: str) -> Path:
    hits = sorted((ROOT / "specs").glob(f"{nn}-*.md"))
    if not hits:
        raise SystemExit(f"Spec not found: specs/{nn}-*.md")
    return hits[0]


def header(path: Path, label: str) -> str:
    m = re.search(rf"^> \*\*{re.escape(label)}:\*\* *(.*)$", path.read_text(), re.M)
    return m.group(1).strip() if m else ""


def section(path: Path, names: str) -> str:
    m = re.search(rf"^## (?:{names})\s*$(.*?)(?=^## |\Z)", path.read_text(), re.M | re.S)
    return m.group(1) if m else ""


def deps(path: Path) -> list[str]:
    return [f"{int(n):02d}" for n in re.findall(r"SPEC (\d+)", header(path, "Depends on"))]


def set_status(path: Path, value: str) -> None:
    text = re.sub(r"^(> \*\*Status:\*\*).*$", rf"\1 {value}", path.read_text(), count=1, flags=re.M)
    path.write_text(text)


def is_critical(path: Path) -> bool:
    titles = "\n".join(re.findall(r"^\d+\. \*\*(.+?)\*\*", section(path, "Plan de implementación|Implementation plan"),
                                  re.M))
    # Objective and step titles only: the scope's "out" list names risky areas the spec does NOT touch.
    tags = re.findall(r"\[crítico\]", section(path, "Criterios de aceptación|Acceptance criteria"))
    return bool(tags) or bool(RISK.search(header(path, "Objective") + "\n" + titles))


def cmd_criteria(path: Path) -> list[str]:
    return re.findall(r"\[cmd\] `([^`]+)`", section(path, "Criterios de aceptación|Acceptance criteria"))


def branch() -> str:
    return sh(["git", "branch", "--show-current"]).stdout.strip()


def dirty(allow: tuple[str, ...] = ()) -> list[str]:
    out = sh(["git", "status", "--porcelain"]).stdout.splitlines()
    return [l for l in out if not l[3:].startswith(("specs/reports/",) + allow)]


def snapshot() -> str:
    return sh(["scripts/spec-snapshot.sh"]).stdout.strip()


# ---------------------------------------------------------------- state

def load_state() -> dict:
    return json.loads(STATE_FILE.read_text()) if STATE_FILE.exists() else {"queue": [], "specs": {}}


def save_state(state: dict) -> None:
    PIPE.mkdir(exist_ok=True)
    STATE_FILE.write_text(json.dumps(state, indent=2, ensure_ascii=False))
    write_pending(state)


def write_pending(state: dict) -> None:
    lines = ["# Decisiones pendientes del pipeline", ""]
    for nn in state["queue"]:
        s = state["specs"].get(nn, {})
        if s.get("phase") not in ("parked", "waiting_merge"):
            continue
        lines += [f"## SPEC {nn} — {s.get('reason', '')}", "", s.get("detail", "").strip() or "-", "",
                  f"Cómo seguir: {s.get('howto', 'scripts/spec_pipeline_serie.py resume')}", ""]
    if len(lines) == 2:
        lines.append("Nada pendiente.")
    PENDING_FILE.write_text("\n".join(lines) + "\n")


def park(state: dict, nn: str, reason: str, detail: str, howto: str, where: str) -> None:
    s = state["specs"][nn]
    s.update(phase="parked", reason=reason, detail=detail, howto=howto, parked_at=where)
    save_state(state)
    if where != "preflight":   # a report file written on main would be committed by the next spec's PR
        report("event", nn, "stopped", f"pipeline: {reason}", f"blocked — {reason}")
    log(f"SPEC {nn} parked: {reason}")


# ---------------------------------------------------------------- claude

def claude(state: dict, nn: str, label: str, prompt: str, agent: str, opts, model: str | None = None,
           effort: str | None = None, resume: str | None = None, schema: dict | None = None) -> dict:
    s = state["specs"][nn]
    cmd = ["claude", "-p", prompt, "--agent", agent, "--output-format", "json",
           "--permission-mode", opts.permission_mode, "--allowedTools", *ALLOWED_TOOLS]
    if model:
        cmd += ["--model", model]
    if effort:
        cmd += ["--effort", effort]
    if resume:
        cmd += ["--resume", resume]
    if schema:
        cmd += ["--json-schema", json.dumps(schema)]
    if opts.budget_usd:
        left = opts.budget_usd - s.get("cost", 0.0)
        if left <= 0:
            raise Stop(f"SPEC {nn}: budget {opts.budget_usd} USD spent")
        cmd += ["--max-budget-usd", f"{left:.2f}"]
    log(f"SPEC {nn}: {label} ({agent}{', ' + model if model else ''})")
    t0 = time.time()
    try:
        p = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, timeout=opts.timeout_min * 60)
    except subprocess.TimeoutExpired:
        report("event", nn, "agent error", f"{label}: timeout after {opts.timeout_min} min")
        return {"is_error": True, "result": "timeout"}
    try:
        res = json.loads(p.stdout)
    except json.JSONDecodeError:
        res = {"is_error": True, "result": (p.stderr or p.stdout)[-500:]}
    u = res.get("usage", {}) or {}
    tokens = sum(int(u.get(k, 0) or 0) for k in ("input_tokens", "output_tokens",
                                                 "cache_creation_input_tokens", "cache_read_input_tokens"))
    cost = float(res.get("total_cost_usd", 0.0) or 0.0)
    s["cost"] = s.get("cost", 0.0) + cost
    report("usage", nn, label, model or "agent-default", str(tokens), str(res.get("num_turns", "-")),
           str(int(time.time() - t0)))
    log(f"SPEC {nn}: {label} done — {tokens} tokens, {cost:.2f} USD, error={bool(res.get('is_error'))}")
    denied = res.get("permission_denials") or []
    if denied:
        # A denied command usually means the allowlist is missing something the spec needs.
        log(f"SPEC {nn}: {label}: {len(denied)} permission denials, first: {json.dumps(denied[0])[:300]}")
    save_state(state)
    return res


def structured(res: dict) -> dict:
    if isinstance(res.get("structured_output"), dict):
        return res["structured_output"]
    m = re.search(r"\{.*\}", res.get("result", "") or "", re.S)
    try:
        return json.loads(m.group(0)) if m else {}
    except json.JSONDecodeError:
        return {}


def impl_status(nn: str) -> str:
    m = re.search(r"^Status: (\w+)", report("last", nn, "Implementer"), re.M)
    return m.group(1) if m else "MISSING"


def verdict(nn: str) -> tuple[str, str]:
    m = re.search(r"^Verdict: (\w+)", report("last", nn, "Verifier"), re.M)
    planner = report("last", nn, "Verifier", "For the planner").strip()
    planner = "" if re.fullmatch(r"[-\s]*(ninguno|none|n/a)?\.?", planner, re.I) else planner
    return (m.group(1) if m else "MISSING"), planner


# ---------------------------------------------------------------- gate

def filtered(text: str, pattern: str, n: int) -> str:
    return "\n".join([l for l in text.splitlines() if re.search(pattern, l)][:n])


def gate(path: Path) -> tuple[bool, str, str]:
    """Build, tests, verify-rules and [cmd] criteria on the current tree. Returns ok, summary, failures."""
    fails, parts = [], []
    # Build and test only through the wrappers (CLAUDE.md, Commands): the toolchain lives in one place.
    wrappers = [ROOT / "scripts" / "build.sh", ROOT / "scripts" / "test.sh"]
    if all(w.exists() for w in wrappers):
        b = sh("scripts/build.sh 2>&1", timeout=1800)
        if b.returncode:
            fails.append("scripts/build.sh FAILED:\n" + b.stdout[-3000:])
        parts.append("build " + ("FAIL" if b.returncode else "OK"))
        if not b.returncode:
            t = sh("scripts/test.sh 2>&1", timeout=3600)
            if t.returncode:
                fails.append("scripts/test.sh FAILED:\n" + t.stdout[-6000:])
            parts.append("tests " + ("FAIL" if t.returncode else "OK"))
    elif (ROOT / "Ecommerce.slnx").exists():
        fails.append("Ecommerce.slnx exists but scripts/build.sh or scripts/test.sh is missing (CLAUDE.md, Commands)")
        parts.append("build/tests FAIL (wrappers missing)")
    else:
        parts.append("build/tests n/a (no solution yet)")
    v = sh("scripts/verify-rules.sh 2>&1")
    m = re.search(r"Summary: (\d+) FAIL, (\d+) WARN", v.stdout)
    parts.append(f"verify-rules {m.group(1)} FAIL {m.group(2)} WARN" if m else "verify-rules ?")
    if v.returncode or (m and m.group(1) != "0"):
        fails.append("scripts/verify-rules.sh:\n" + filtered(v.stdout, r"FAIL", 20))
    bad = []
    for c in cmd_criteria(path):
        r = sh(c, timeout=900)
        if r.returncode:
            bad.append(f"$ {c}\n(exit {r.returncode}) {(r.stdout + r.stderr)[-400:]}")
    parts.append(f"cmd criteria {'OK' if not bad else f'{len(bad)} FAIL'}")
    fails += bad
    return not fails, ", ".join(parts), "\n\n".join(fails)


# ---------------------------------------------------------------- phases

def preflight(state: dict, nn: str, path: Path, opts) -> str:
    """Returns 'ok', 'audit' or 'parked'."""
    status = header(path, "Status")
    if status in IMPLEMENTED:
        return "done"
    if status not in APPROVED:
        park(state, nn, f"status '{status}', not Approved", "", "aprobar la spec, commit en main, resume", "preflight")
        return "parked"
    for d in deps(path):
        dstate = state["specs"].get(d, {})
        if opts.dry_run and d in opts.assumed:
            continue
        if header(spec_file(d), "Status") not in IMPLEMENTED:
            why = dstate.get("reason", "not implemented") if dstate else "not in this run and not implemented"
            park(state, nn, f"waits for SPEC {d} ({why})", "", "resolver SPEC " + d + ", luego resume", "preflight")
            return "parked"
    lint = sh(["scripts/spec-lint.sh", nn])
    if lint.returncode:
        park(state, nn, "spec-lint FAIL", lint.stdout, f"/spec-audit {nn}, commit en main, resume", "preflight")
        return "parked"
    refs = sh(["scripts/spec-refs.sh", nn]).stdout
    m = re.search(r"not declared \(.*?\): (\d+)", refs)
    undeclared = int(m.group(1)) if m else 0
    changed = re.search(r"## Files named by the spec that changed.*?\n(.*?)\n\n", refs, re.S)
    changed_n = len([l for l in (changed.group(1) if changed else "").splitlines()
                     if l.startswith("- ") and not l.startswith(("- none", "- commits", "- skipped"))])
    needs_docker = (ROOT / "Ecommerce.slnx").exists() or any("docker" in c for c in cmd_criteria(path))
    if needs_docker and sh("docker info", timeout=30).returncode:
        raise Stop("Docker is not running")
    log(f"SPEC {nn}: preflight OK (not declared {undeclared}, changed files {changed_n})")
    return "audit" if (undeclared or changed_n) else "ok"


def audit(state: dict, nn: str, slug: str, opts) -> bool:
    res = claude(state, nn, "Auditor", f"SPEC {slug}. Audit before implementation.", "spec-auditor", opts,
                 schema=AUDIT_SCHEMA)
    out = structured(res)
    fixes = "; ".join(out.get("fixes", [])) or "none"
    report("event", nn, "auto-audit", f"verdict {out.get('verdict', '?')}; fixes: {fixes}")
    if out.get("verdict") == "ready":
        return True
    detail = json.dumps(out.get("decisions", []), ensure_ascii=False, indent=2) if out else res.get("result", "")
    park(state, nn, "auto-audit needs a decision", detail,
         f"/spec-audit {nn} (o editar la spec), commit en main, resume", "audit")
    # The auditor may have edited the spec on main: later specs cannot start on a dirty main.
    if dirty():
        raise Stop(f"SPEC {nn}: auto-audit left spec edits on main; decide and commit them, then resume")
    return False


def implementer_ok(state: dict, nn: str, res: dict) -> bool:
    st = impl_status(nn)
    if st == "COMPLETE":
        return True
    if st in ("PARTIAL", "BLOCKED"):
        gap = report("last", nn, "Implementer", "GAP")
        park(state, nn, f"implementer {st}", gap,
             f'scripts/spec_pipeline_serie.py answer {nn} "<respuesta>" y luego resume', "implement")
    else:
        park(state, nn, "implementer ended without a report", str(res.get("result", ""))[-800:],
             f"revisar .pipeline/pipeline.log; scripts/spec_pipeline_serie.py reset {nn}", "implement")
    raise Stop(f"SPEC {nn}: work left on its branch")


def run_gate(state: dict, nn: str, path: Path, opts) -> str:
    s = state["specs"][nn]
    while True:
        ok, summary, fails = gate(path)
        report("event", nn, "gate", ("passed — " if ok else "failed — ") + summary)
        if ok:
            snap = snapshot()
            s.setdefault("snapshots", []).append(snap)
            save_state(state)
            return f"Gate: passed at snapshot {snap} — {summary}"
        s["gate_fixes"] = s.get("gate_fixes", 0) + 1
        if s["gate_fixes"] > 2:
            park(state, nn, "gate still failing after 2 fixes", fails[:3000],
                 f"arreglar en la rama spec-{nn}-..., luego resume", "gate")
            raise Stop(f"SPEC {nn}: work left on its branch")
        res = claude(state, nn, f"Implementer gate fix {s['gate_fixes']}",
                     "The pipeline gate failed on your changes. Fix only these failures, run the failing "
                     "check again, then append your report (correction mode):\n\n" + fails[:6000],
                     "spec-implementer", opts, resume=s.get("session"))
        implementer_ok(state, nn, res)


def verify_loop(state: dict, nn: str, slug: str, path: Path, opts) -> None:
    s = state["specs"][nn]
    critical = is_critical(path)
    while True:
        rnd = s.get("round", 1)
        gate_line = run_gate(state, nn, path, opts)
        model = opts.verifier or ("opus" if rnd == 1 and critical else "sonnet")
        effort = None if (opts.verifier or rnd == 1) else "medium"
        report("state", nn, f"running — round {rnd} verifier")
        prompt = f"SPEC {slug}. Round {rnd}.\n{gate_line}\nImplementer report: scripts/spec-report.sh last {nn} Implementer"
        if rnd > 1:
            snaps = s["snapshots"]
            prompt += (f"\nPrevious verifier report: scripts/spec-report.sh last {nn} Verifier"
                       f"\nDiff since the previous round: git diff {snaps[-2]} {snaps[-1]} -- . ':!specs/reports'")
        claude(state, nn, f"Verifier round {rnd}", prompt, "spec-verifier", opts, model=model, effort=effort)
        v, planner = verdict(nn)
        if planner:
            park(state, nn, "verifier: item for the planner", planner,
                 f'scripts/spec_pipeline_serie.py answer {nn} "<decisión>" (editar la spec si cambia), resume',
                 "verify")
            raise Stop(f"SPEC {nn}: work left on its branch")
        if v == "APPROVED":
            return
        if rnd >= opts.max_rounds + s.get("extra_rounds", 0):
            park(state, nn, f"round limit ({rnd} rounds without approval)",
                 report("last", nn, "Verifier", "Deviations (blocking)"),
                 f'scripts/spec_pipeline_serie.py answer {nn} "one more round" o arreglar a mano, resume', "verify")
            raise Stop(f"SPEC {nn}: work left on its branch")
        s["round"] = rnd + 1
        save_state(state)
        report("state", nn, f"running — round {rnd + 1} implementer")
        res = claude(state, nn, f"Implementer correction round {rnd}",
                     f"Correction round {rnd}. Apply only the corrections in:\n"
                     f"scripts/spec-report.sh last {nn} Verifier \"Deviations (blocking)\"",
                     "spec-implementer", opts, resume=s.get("session"))
        implementer_ok(state, nn, res)


def ship(state: dict, nn: str, path: Path, opts) -> str:
    s = state["specs"][nn]
    critical = is_critical(path)
    if header(path, "Status") not in IMPLEMENTED:
        set_status(path, "Implementado")
        report("event", nn, "approved", f"pipeline: {s.get('round', 1)} rounds, est. cost {s.get('cost', 0):.2f} USD",
               "approved — awaiting ship")
    while True:
        args = ["scripts/spec-ship-auto.sh", nn, "--yes", "--quiet"]
        if critical and not opts.merge_critical:
            args.append("--no-merge")
        log(f"SPEC {nn}: shipping ({' '.join(args[2:])})")
        r = sh(args, timeout=7200)
        log(f"SPEC {nn}: ship exit {r.returncode} — {r.stdout.strip().splitlines()[-1] if r.stdout.strip() else ''}")
        if r.returncode == 0:
            return "done"
        if r.returncode == 10:
            sh(["git", "checkout", "-q", "main"])
            s.update(phase="waiting_merge", reason="critical spec: PR open, review and merge it",
                     detail=r.stdout[-500:], howto="revisar y hacer merge del PR en GitHub, luego resume")
            save_state(state)
            return "waiting_merge"
        if r.returncode == 20 and s.get("ci_fixes", 0) < 1:
            s["ci_fixes"] = s.get("ci_fixes", 0) + 1
            ci_log = (PIPE / f"ci-{nn}.log").read_text() if (PIPE / f"ci-{nn}.log").exists() else r.stdout
            res = claude(state, nn, "Implementer CI fix",
                         "CI failed on the pull request. Fix only this failure, then append your report "
                         "(correction mode):\n\n" + ci_log[-6000:], "spec-implementer", opts, resume=s.get("session"))
            implementer_ok(state, nn, res)
            run_gate(state, nn, path, opts)
            continue
        park(state, nn, f"ship failed (exit {r.returncode})", (r.stdout + r.stderr)[-3000:],
             f"scripts/spec-ship-auto.sh {nn} a mano, luego resume", "ship")
        raise Stop(f"SPEC {nn}: PR or branch left open")


def process(state: dict, nn: str, opts) -> str:
    path = spec_file(nn)
    slug = path.stem
    s = state["specs"].setdefault(nn, {"phase": "pending"})
    if s.get("phase") == "waiting_merge":
        pr = sh(["gh", "pr", "view", f"spec-{slug}", "--json", "state", "-q", ".state"]).stdout.strip()
        if pr == "MERGED":
            s.update(phase="done")
            save_state(state)
            return "done"
        return "waiting_merge"
    if s.get("phase") == "parked":
        if s.get("parked_at") in ("preflight", "audit"):
            s.update(phase="pending", reason="", detail="")   # the user may have fixed the spec: retry
        elif s.get("answer"):
            pass                                 # handled below
        else:
            return "parked"

    on_branch = branch() == f"spec-{slug}"
    if not on_branch and not opts.dry_run:
        if branch() != "main":
            raise Stop(f"on branch '{branch()}', expected main or spec-{slug}")
        if dirty():
            raise Stop("main has uncommitted changes (commit spec approvals before running the pipeline)")

    if s.get("phase") == "pending":
        pre = preflight(state, nn, path, opts)
        if pre in ("done", "parked"):
            if pre == "done":
                s.update(phase="done")
                save_state(state)
            return pre
        if opts.dry_run:
            log(f"SPEC {nn}: dry-run — would {'audit and ' if pre == 'audit' else ''}implement "
                f"(verifier round 1: {opts.verifier or ('opus' if is_critical(path) else 'sonnet')}, "
                f"{'PR left open' if is_critical(path) and not opts.merge_critical else 'auto-merge'})")
            opts.assumed.add(nn)
            return "dry-run"
        report("init", nn)
        report("event", nn, "run started", "scripts/spec_pipeline_serie.py; branch " + branch())
        if pre == "audit" and not audit(state, nn, slug, opts):
            return "parked"
        s.update(phase="implement", round=1)
        save_state(state)
        report("state", nn, "running — round 1 implementer")
        res = claude(state, nn, "Implementer round 1", f"SPEC {slug}. Round 1. Implement the full spec.",
                     "spec-implementer", opts)
        if res.get("session_id"):
            s["session"] = res["session_id"]
        if res.get("is_error") and impl_status(nn) == "MISSING":
            report("event", nn, "agent error", str(res.get("result", ""))[:300])
            res = claude(state, nn, "Implementer round 1 retry", f"SPEC {slug}. Round 1. Implement the full spec.",
                         "spec-implementer", opts, resume=s.get("session"))
        implementer_ok(state, nn, res)
        s["phase"] = "verify"
        save_state(state)
    elif s.get("phase") == "parked" and s.get("answer"):
        answer = s.pop("answer")
        where = s.get("parked_at")
        report("event", nn, "GAP answered" if where == "implement" else "planner item decided", answer)
        if s.get("reason", "").startswith("round limit"):
            # Any answer to the round limit means: one more correction round.
            s["extra_rounds"] = s.get("extra_rounds", 0) + 1
            s["round"] = s.get("round", 1) + 1
            prompt = (f"Correction round {s['round'] - 1}. Apply only the corrections in:\n"
                      f"scripts/spec-report.sh last {nn} Verifier \"Deviations (blocking)\"\nUser note: {answer}")
        elif where == "verify":
            s["round"] = s.get("round", 1) + 1
            prompt = (f"Planner decision from the user: {answer}. Apply it (the spec may have been updated), "
                      f"then append your report (correction mode).")
        else:
            prompt = f"GAP answer: {answer}. Continue, then append your report."
        res = claude(state, nn, "Implementer answer", prompt, "spec-implementer", opts, resume=s.get("session"))
        implementer_ok(state, nn, res)
        s["phase"] = "verify"
        save_state(state)

    if s.get("phase") == "verify":
        verify_loop(state, nn, slug, path, opts)
        s["phase"] = "ship"
        save_state(state)
    if s.get("phase") == "ship":
        out = ship(state, nn, path, opts)
        if out == "done":
            s["phase"] = "done"
            save_state(state)
            log(f"SPEC {nn}: done — est. cost {s.get('cost', 0):.2f} USD")
        return out
    return s.get("phase", "?")


# ---------------------------------------------------------------- commands

def expand(items: list[str]) -> list[str]:
    out = []
    for it in items:
        m = re.fullmatch(r"(\d+)-(\d+)", it)
        if m:
            out += [f"{n:02d}" for n in range(int(m.group(1)), int(m.group(2)) + 1)]
        else:
            out.append(f"{int(it.split('-')[0]):02d}")
    return out


def run(state: dict, opts) -> int:
    if branch() == "main" and not dirty() and not opts.dry_run:
        sh(["git", "pull", "-q", "--ff-only"])
    results = {}
    try:
        for nn in state["queue"]:
            if state["specs"].get(nn, {}).get("phase") == "done":
                results[nn] = "done"
                continue
            results[nn] = process(state, nn, opts)
    except Stop as e:
        log(f"STOP: {e}")
        save_state(state)
        print_status(state)
        return 1
    save_state(state)
    print_status(state)
    return 0 if all(v == "done" for v in results.values()) else 1


def print_status(state: dict) -> None:
    print("\nSPEC  phase           cost USD  reason")
    for nn in state["queue"]:
        s = state["specs"].get(nn, {})
        reason = s.get("reason", "") if s.get("phase") in ("parked", "waiting_merge") else ""
        print(f"{nn:5} {s.get('phase', 'pending'):15} {s.get('cost', 0):8.2f}  {reason}")
    print(f"\nPending decisions: {PENDING_FILE.relative_to(ROOT)}   Log: {LOG_FILE.relative_to(ROOT)}")


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="command", required=True)
    for name in ("run", "resume"):
        p = sub.add_parser(name)
        if name == "run":
            p.add_argument("specs", nargs="+")
        p.add_argument("--budget-usd", type=float)
        p.add_argument("--max-rounds", type=int, default=3)
        p.add_argument("--verifier", choices=["opus", "sonnet"])
        p.add_argument("--merge-critical", action="store_true")
        p.add_argument("--permission-mode", default="acceptEdits")
        p.add_argument("--timeout-min", type=int, default=60)
        p.add_argument("--dry-run", action="store_true")
    sub.add_parser("status")
    p = sub.add_parser("answer")
    p.add_argument("spec")
    p.add_argument("text")
    p = sub.add_parser("reset")
    p.add_argument("spec")
    opts = ap.parse_args()
    opts.assumed = set()

    state = load_state()
    if opts.command == "run":
        queue = expand(opts.specs)
        for nn in queue:
            spec_file(nn)
        state = {"queue": queue, "specs": {nn: state["specs"].get(nn, {"phase": "pending"}) for nn in queue},
                 "started": dt.datetime.now().isoformat(timespec="seconds")}
        save_state(state)
        return run(state, opts)
    if opts.command == "resume":
        if not state["queue"]:
            raise SystemExit("No previous run in .pipeline/state.json")
        return run(state, opts)
    if opts.command == "status":
        print_status(state)
        if PENDING_FILE.exists():
            print("\n" + PENDING_FILE.read_text())
        return 0
    nn = expand([opts.spec])[0]
    if nn not in state["specs"]:
        raise SystemExit(f"SPEC {nn} is not in the current run")
    if opts.command == "answer":
        if state["specs"][nn].get("phase") != "parked":
            raise SystemExit(f"SPEC {nn} is not parked")
        state["specs"][nn]["answer"] = opts.text
    else:
        state["specs"][nn] = {"phase": "pending"}
    save_state(state)
    print(f"SPEC {nn}: saved. Next: scripts/spec_pipeline_serie.py resume")
    return 0


if __name__ == "__main__":
    sys.exit(main())
