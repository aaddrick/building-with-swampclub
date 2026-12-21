#!/usr/bin/env python3
"""Load rates from trigger-set runs.

    trigger_report.py <results dir> [<results dir> ...]

For each results directory (one arm), counts the runs in which this skill and
the official `swamp` skill were loaded, split into cases that should load this
skill (trigger-should) and cases that should not (trigger-shouldnot).
"""
import json
import sys


def loads(run):
    g = {x.get("name") or x.get("id"): x.get("passed") for x in run.get("graders", run.get("graderResults", []))}
    return bool(g.get("indicator-loaded-this-skill")), bool(g.get("indicator-loaded-official-skill"))


for out in sys.argv[1:]:
    d = json.load(open(f"{out}/aggregate-result.json"))
    tally = {"should": [0, 0, 0], "shouldnot": [0, 0, 0]}  # runs, ours, official
    rows = []
    for c in d["cases"]:
        group = "shouldnot" if c["name"].startswith("shouldnot-") else "should" if c["name"].startswith("should-") else None
        if not group:
            continue
        for runs in c["arms"].values():
            ours = sum(loads(r)[0] for r in runs)
            off = sum(loads(r)[1] for r in runs)
            t = tally[group]; t[0] += len(runs); t[1] += ours; t[2] += off
            rows.append(f"  {c['name']:<34} ours {ours}/{len(runs)}  official {off}/{len(runs)}")
    print(out)
    print("\n".join(rows))
    for g, (n, ours, off) in tally.items():
        if n:
            print(f"  {g:<10} this skill loaded {ours}/{n} ({ours/n:.0%}), official {off}/{n} ({off/n:.0%})")
