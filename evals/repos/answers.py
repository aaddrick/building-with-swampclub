#!/usr/bin/env python3
"""Prints each run's final answer, for reading scenario runs against their rubric.

    answers.py <results dir> [<results dir> ...]
"""
import glob
import json
import os
import sys

for out in sys.argv[1:]:
    for run in sorted(glob.glob(os.path.join(out, "runs", "*"))):
        result, skills = "", []
        for line in open(os.path.join(run, "trace.jsonl"), encoding="utf-8", errors="replace"):
            try:
                ev = json.loads(line)
            except ValueError:
                continue
            if ev.get("type") == "result":
                result = ev.get("result") or ""
            elif ev.get("type") == "assistant":
                skills += [c["input"].get("skill") for c in ev["message"].get("content", [])
                           if c.get("type") == "tool_use" and c.get("name") == "Skill"]
        print(f"\n########## {os.path.basename(out)} / {os.path.basename(run)}  skills={skills}\n{result}")
