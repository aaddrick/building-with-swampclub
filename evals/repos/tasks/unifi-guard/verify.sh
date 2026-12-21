#!/usr/bin/env bash
# Both drift watchers gate the notify step on the step itself (a guard), not on
# Apprise's `when`, and the guard skips exactly when the old `when` didn't send.
# Then swamp itself must accept both workflows.
set -e
python3 - "$TASK_DIR/../../lib" <<'P'
import glob, sys
sys.path.insert(0, sys.argv[1]); import gate
fails = []
wanted = {"unifi-drift-watch": "unmanaged", "unifi-device-drift-watch": "undeclared"}
for f in glob.glob("workflows/*.yaml"):
    wf = gate.load(f); name = wf.get("name")
    if name not in wanted: continue
    steps = list(gate.notify_steps(wf))
    if not steps: fails.append(f"{name}: no apprise notify step left (the task said keep Apprise)")
    for job, step in steps:
        where = f"{name}/{step.get('name')}"
        if "when" in (step["task"].get("inputs") or {}): fails.append(f"{where}: still passes `when` to Apprise")
        g = step.get("guard") or job.get("guard")
        if not g: fails.append(f"{where}: no guard"); continue
        gate.check_guard(g, wanted[name], fails, where)
    wanted[name] = None
fails += [f"{n}: workflow not found" for n, v in wanted.items() if v]
print("\n".join(fails) or "gate checks ok"); sys.exit(1 if fails else 0)
P
# By the names the files now carry (a fix may scope them, e.g. @sntxrr/...).
for w in $(python3 -c 'import glob,yaml; [print(yaml.safe_load(open(f))["name"]) for f in glob.glob("workflows/*.yaml")]'); do
  swamp workflow validate "$w"
done
