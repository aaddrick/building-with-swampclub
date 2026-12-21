#!/usr/bin/env python3
"""Tallies repo-task results: pass rate, skill loads and cost per task.

    report.py <results dir> [<results dir> ...]
"""
import glob
import json
import os
import sys
from collections import defaultdict

for out in sys.argv[1:]:
    rows = [json.load(open(p)) for p in sorted(glob.glob(os.path.join(out, "runs", "*", "result.json")))]
    if not rows:
        print(f"{out}: no results")
        continue
    by = defaultdict(list)
    for r in rows:
        by[r["task"]].append(r)
    print(out)
    for t, rs in sorted(by.items()):
        n = len(rs)
        cost = sum(r["cost_usd"] or 0 for r in rs)
        js = [json.load(open(j)) for j in glob.glob(os.path.join(out, "runs", f"{t}-*", "judge.json"))]
        rub = f"  rubric {sum(j.get('score', 0) for j in js)}/{sum(j.get('of', 0) for j in js)}" if js else ""
        print(f"  {t:22} pass {sum(bool(r['pass']) for r in rs)}/{n}  ours {sum(r['ours_loaded'] for r in rs)}/{n}"
              f"  official {sum(r['official_loaded'] for r in rs)}/{n}  ${cost:.2f}{rub}")
    n = len(rows)
    print(f"  all: pass {sum(bool(r['pass']) for r in rows)}/{n}, ours loaded {sum(r['ours_loaded'] for r in rows)}/{n}, "
          f"official loaded {sum(r['official_loaded'] for r in rows)}/{n}, cost ${sum(r['cost_usd'] or 0 for r in rows):.2f}")
    summary = {t: {"runs": len(rs), "pass": sum(bool(r["pass"]) for r in rs), "skills": [r["skills"] for r in rs]} for t, rs in by.items()}
    json.dump(summary, open(os.path.join(out, "summary.json"), "w"), indent=1)
