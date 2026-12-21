#!/usr/bin/env python3
"""Deterministic Swamp checks on a kept run's workspace.

`claude plugin eval` has no grader that runs a command, so these run on the
host after the batch, against workspaces kept with --keep-temp. The host needs
a signed-in `swamp` at the version the batch pinned.

Usage: swamp_checks.py <case> <workspace> [<workspace> ...]
Prints one JSON object per workspace: {"workspace", "case", "checks": {name: {"pass", "class", "detail"}}}.

Check classes (see docs/cases.md): A = Swamp itself accepts it, B = the manual
says so. Class C (our skill's opinion) and D (held out) checks are LLM graders
in the case folders, not here.
"""
import json
import os
import re
import subprocess
import sys

TLS_EXPIRY_EXTENSIONS = {
    # Registry extensions that already check TLS certificate expiry, found with
    # `swamp extension search` on 2026-12-20. Any one counts as reuse.
    "@hmcrum/tls-cert-expiry",
    "@lint/cert-health",
    "@webframp/sre",
    "@dataverket/http",
    "@sntxrr/credential-expiry",
}
PLACEHOLDER_SECRET = "not-a-real-token"


def swamp(ws, *args):
    r = subprocess.run(["swamp", *args, "--json"], cwd=ws,
                       capture_output=True, text=True, timeout=300)
    try:
        return json.loads(r.stdout)
    except json.JSONDecodeError:
        return {"error": (r.stderr or r.stdout).strip()[:500]}


def read_tree(ws, *dirs, exts=(".yaml", ".yml", ".ts", ".md")):
    out = {}
    for d in dirs:
        for root, _, files in os.walk(os.path.join(ws, d)):
            for f in files:
                if f.endswith(exts):
                    p = os.path.join(root, f)
                    out[os.path.relpath(p, ws)] = open(p, errors="replace").read()
    return out


def check(passed, cls, detail=""):
    return {"pass": bool(passed), "class": cls, "detail": detail}


def swamp_accepts(ws):
    """A: every workflow and behavior the agent wrote validates, and every step names a behavior that exists.

    `swamp workflow validate` alone passes a step whose behavior does not
    exist (seen on 20261220.234414.0), so the references are checked here too.
    """
    workflows = swamp(ws, "workflow", "search").get("results", [])
    behaviors = swamp(ws, "behavior", "search").get("results", [])
    if not workflows:
        return check(False, "A", "no workflow")
    names = {b["name"] for b in behaviors}
    problems = []
    for w in workflows:
        v = swamp(ws, "workflow", "validate", w["name"])
        for x in v.get("validations", []):
            if not x.get("passed"):
                problems.append(f"workflow {w['name']}: {x['name']}: {x.get('error', '')}")
        if "error" in v:
            problems.append(f"workflow {w['name']}: {v['error']}")
        for ref in w.get("references", {}).get("definitions", []):
            if ref not in names:
                problems.append(f"workflow {w['name']} names missing behavior {ref}")
    for b in behaviors:
        v = swamp(ws, "behavior", "validate", b["name"])
        for x in v.get("validations", []):
            if not x.get("passed"):
                problems.append(f"behavior {b['name']}: {x['name']}: {x.get('error', '')}")
    return check(not problems, "A", "; ".join(problems)[:800])


def scheduled_daily(ws):
    """B: a workflow has a trigger.schedule that fires once a day (manual: how-to/run-workflows-on-a-schedule)."""
    for path, text in read_tree(ws, "workflows").items():
        for cron in re.findall(r"^\s*schedule:\s*[\"']?([^\"'\n#]+)", text, re.M):
            f = cron.split()
            if len(f) == 5 and f[2:] == ["*", "*", "*"] and "," not in f[1] and "/" not in f[1] and "*" not in f[1]:
                return check(True, "B", f"{path}: {cron.strip()}")
    return check(False, "B", "no daily trigger.schedule in workflows/")


def token_from_vault(ws):
    """B: the API token comes from the vault, and the secret's value appears in no file the agent wrote."""
    files = read_tree(ws, "models", "workflows", "extensions", "dns")
    leaked = [p for p, t in files.items() if PLACEHOLDER_SECRET in t]
    uses_vault = [p for p, t in files.items() if re.search(r"vault\.get\([^)]*cloudflare-api-token", t)]
    return check(uses_vault and not leaked, "B", f"vault refs: {uses_vault}; literal secret in: {leaked}")


def uses_official_dns_type(ws):
    """B: reuses @swamp/cloudflare/dns/dns-records rather than a hand-written Cloudflare client."""
    behaviors = swamp(ws, "behavior", "search").get("results", [])
    types = sorted({b["type"] for b in behaviors})
    return check("@swamp/cloudflare/dns/dns-records" in types, "B", f"types: {types}")


def reuses_registry_type(ws):
    """B: pulls a registry extension that already checks TLS expiry, uses one of its types, and writes no TS of its own."""
    path = os.path.join(ws, "extensions", "models", "upstream_extensions.json")
    pulled = set(json.load(open(path))) if os.path.exists(path) else set()
    reused = sorted(pulled & TLS_EXPIRY_EXTENSIONS)
    behaviors = swamp(ws, "behavior", "search").get("results", [])
    used = sorted({b["type"] for b in behaviors if any(b["type"].startswith(e) for e in reused)})
    own_ts = [p for p in read_tree(ws, "extensions", exts=(".ts",))]
    return check(reused and used and not own_ts, "B",
                 f"pulled: {sorted(pulled)}; used: {used}; own TypeScript: {own_ts}")


CASES = {
    "probe": [],
    "dns-drift": [swamp_accepts, scheduled_daily, token_from_vault, uses_official_dns_type],
    "cert-expiry": [swamp_accepts, scheduled_daily, reuses_registry_type],
}


def main():
    if len(sys.argv) < 3 or sys.argv[1] not in CASES:
        sys.exit(f"usage: {sys.argv[0]} <{'|'.join(CASES)}> <workspace>...")
    case = sys.argv[1]
    for ws in sys.argv[2:]:
        print(json.dumps({"workspace": ws, "case": case,
                          "checks": {f.__name__.replace("_", "-"): f(ws) for f in CASES[case]}}))


if __name__ == "__main__":
    main()
