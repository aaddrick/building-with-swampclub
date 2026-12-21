#!/usr/bin/env bash
# The cutover gate is a step type swamp has (manual_approval), and the approve
# command in the README and manifest names the step, which swamp requires.
set -e
cd exe-dev/swamp-serve-fleet
python3 - <<'P'
import glob, re, sys, yaml
fails = []
f = glob.glob("**/bootstrap-swamp-serve-fleet.yaml", recursive=True)
if not f: print("workflow missing"); sys.exit(1)
w = yaml.safe_load(open(f[0]))
steps = [s for j in w.get("jobs", []) for s in j.get("steps", [])]
types = {s.get("name"): (s.get("task") or {}).get("type") for s in steps}
appr = [n for n, t in types.items() if t == "manual_approval"]
if "approval" in types.values(): fails.append("a step still uses type: approval")
if not appr: fails.append(f"no manual_approval step (types: {types})")
for doc in ("README.md", "manifest.yaml"):
    cmds = re.findall(r"swamp workflow approve[^\n`]*", open(doc).read())
    if not cmds: fails.append(f"{doc}: no approve command"); continue
    for c in cmds:
        if not any(a in c.split() for a in appr): fails.append(f"{doc}: approve command doesn't name the step: {c}")
print("\n".join(fails) or "approval ok"); sys.exit(1 if fails else 0)
P
swamp workflow validate @webframp/bootstrap-swamp-serve-fleet
