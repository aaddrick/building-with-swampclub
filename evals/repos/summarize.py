#!/usr/bin/env python3
"""Writes result.json for one repo-task run from its trace and verifier exit.

    summarize.py <run dir> <task> <run> <arm> <mode> <verify exit> <seconds>
"""
import json
import os
import re
import sys

res, task, run, arm, mode, verify, secs = sys.argv[1:8]
skills, cost, turns, is_error, result_text = [], None, None, None, ""
trace = os.path.join(res, "trace.jsonl")
if os.path.exists(trace):
    for line in open(trace, encoding="utf-8", errors="replace"):
        try:
            ev = json.loads(line)
        except ValueError:
            continue
        if ev.get("type") == "assistant":
            for c in ev.get("message", {}).get("content", []):
                if c.get("type") == "tool_use" and c.get("name") == "Skill":
                    skills.append(str(c.get("input", {}).get("skill", "")))
        elif ev.get("type") == "result":
            cost = ev.get("total_cost_usd")
            turns = ev.get("num_turns")
            is_error = ev.get("is_error")
            result_text = (ev.get("result") or "")[-1500:]

# Any skill from our plugin. The official skills are swamp and swamp-getting-started.
ours_set = {"building-with-swampclub", "judging-swamp-fit",
            "wiring-swamp-workflows", "swamp-prior-art", "swamp-failure-modes"}
ours = any(s.split(":")[-1] in ours_set for s in skills)
official = [s for s in skills if re.fullmatch(r"(?:[\w-]+:)?swamp(?:-getting-started)?", s)]
out = {
    "task": task, "run": int(run), "arm": arm, "mode": mode,
    "pass": None if verify == "-1" else verify == "0", "verify_exit": int(verify), "seconds": int(secs),
    "skills": skills, "ours_loaded": ours, "official_loaded": bool(official),
    "cost_usd": cost, "turns": turns, "is_error": is_error,
    "diff_lines": sum(1 for _ in open(os.path.join(res, "diff.patch"), errors="replace")),
    "result_tail": result_text,
}
json.dump(out, open(os.path.join(res, "result.json"), "w"), indent=1)
