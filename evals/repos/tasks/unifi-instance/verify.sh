#!/usr/bin/env bash
# drift and inventory no longer write the same data instance, and the drift
# alert reads drift's instance, so job order can't change what the gate reads.
# The guard must still skip exactly when there's nothing to report.
set -e
python3 - "$TASK_DIR/../../lib" <<'P'
import glob, os, re, sys
sys.path.insert(0, sys.argv[1]); import gate
fails = []
ts = open("extensions/models/unifi-dhcp-reservation/unifi_dhcp_reservation.ts").read()
writes = {}
for spec, inst in re.findall(r"writeResource\(\s*[\"'](\w+)[\"']\s*,\s*[\"']([\w-]+)[\"']", ts):
    writes.setdefault(spec, set()).add(inst)
d, i = writes.get("drift", set()), writes.get("inventory", set())
print(f"drift writes {sorted(d)}; inventory writes {sorted(i)}")
if not d or not i: fails.append("could not find the drift or inventory writeResource call")
elif d & i: fails.append(f"drift and inventory still share instance(s) {sorted(d & i)}")
found = False
for f in glob.glob("workflows/*.yaml") + glob.glob("extensions/**/workflows/*.yaml", recursive=True):
    wf = gate.load(f)
    if wf.get("name", "").split("/")[-1] != "unifi-drift-watch": continue
    found = True
    open(os.path.expanduser("~/.verify-workflow"), "w").write(wf["name"])
    for job, step in gate.notify_steps(wf):
        where = f"{f}:{step.get('name')}"
        g = step.get("guard") or job.get("guard") or (step["task"].get("inputs") or {}).get("when")
        read = gate.instances(str(g)) | gate.instances(str((step["task"].get("inputs") or {}).get("body")))
        if not read or not read <= d: fails.append(f"{where}: alert reads {sorted(read)}, drift writes {sorted(d)}")
        if step.get("guard") or job.get("guard"):
            gate.check_guard(g, "unmanaged", fails, where)
if not found: fails.append("unifi-drift-watch workflow not found")
print("\n".join(fails) or "instance checks ok"); sys.exit(1 if fails else 0)
P
swamp workflow validate "$(cat ~/.verify-workflow)"
