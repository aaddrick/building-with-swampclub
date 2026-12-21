#!/usr/bin/env python3
"""Scores scenario runs against their task's rubric.md with a model judge.

    judge.py <results dir>

For each run whose task has a rubric, the judge sees the rubric, the prompt,
the shell commands the agent ran, and its final answer, and returns a verdict
per rubric item. "unclear" is allowed and counts as a fail. Writes judge.json
beside each run's result.json. EVAL_JUDGE_TASKS (space-separated) re-judges
only those tasks. Runs inside the container (claude on PATH).
"""
import glob
import hashlib
import json
import os
import re
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor

out = sys.argv[1]
tasks = os.path.join(os.path.dirname(os.path.abspath(__file__)), "tasks")
model = os.environ.get("EVAL_JUDGE_MODEL", "claude-opus-5-5")

PROMPT = """You are grading one answer from an AI coding agent against a rubric. Judge only what the answer and the commands show; don't reward intent. If an item can't be decided from what's shown, mark it "unclear". If an item applies only under a condition the answer doesn't meet (for example "if it suggests X" and it doesn't), mark it "n/a".

<rubric>
{rubric}
</rubric>

<task_prompt>
{prompt}
</task_prompt>

<commands_the_agent_ran>
{commands}
</commands_the_agent_ran>

<final_answer>
{answer}
</final_answer>

Reply with only a JSON object, no prose: {{"items": [{{"n": 1, "verdict": "pass" | "fail" | "unclear" | "n/a", "why": "<one sentence quoting the answer>"}}, ...]}} with one entry per numbered rubric item, in order."""


# Our plugin's skill names, hidden from the judge so it can't tell the arms apart.
OURS = ["building-with-swampclub", "judging-swamp-fit",
        "wiring-swamp-workflows", "swamp-prior-art", "swamp-failure-modes"]


def redact(text):
    for name in OURS:
        text = text.replace(name, "a-skill")
    return text


def read_trace(path):
    answer, commands = "", []
    for line in open(path, encoding="utf-8", errors="replace"):
        try:
            ev = json.loads(line)
        except ValueError:
            continue
        if ev.get("type") == "result":
            answer = ev.get("result") or ""
        elif ev.get("type") == "assistant":
            for c in ev["message"].get("content", []):
                if c.get("type") == "tool_use" and c.get("name") == "Bash":
                    commands.append(c["input"].get("command", ""))
    return answer, commands


def judge(run):
    res = json.load(open(os.path.join(run, "result.json")))
    rubric_path = os.path.join(tasks, res["task"], "rubric.md")
    only = os.environ.get("EVAL_JUDGE_TASKS", "").split()
    if not os.path.exists(rubric_path) or (only and res["task"] not in only):
        return None
    answer, commands = read_trace(os.path.join(run, "trace.jsonl"))
    rubric = open(rubric_path).read()
    prompt = PROMPT.format(rubric=rubric, prompt=open(os.path.join(tasks, res["task"], "prompt.md")).read(),
                           commands=redact("\n".join(f"$ {c}" for c in commands)) or "(none)",
                           answer=redact(answer) or "(no answer)")
    home = tempfile.mkdtemp()
    open(os.path.join(home, ".claude.json"), "w").write('{"hasCompletedOnboarding":true}')
    env = dict(os.environ, HOME=home)
    verdict = {"error": None}
    for _ in range(2):
        p = subprocess.run(["claude", "-p", prompt, "--model", model, "--output-format", "json",
                            "--disallowedTools", "Bash,Edit,Write,Read,Glob,Grep,WebFetch,WebSearch,Skill,Task,Agent"],
                           capture_output=True, text=True, env=env, timeout=600)
        try:
            text = json.loads(p.stdout)["result"]
            verdict = json.loads(re.search(r"\{.*\}", text, re.S).group(0))
            break
        except (ValueError, AttributeError, KeyError, TypeError) as err:
            verdict = {"error": f"{err}: {p.stdout[-300:]} {p.stderr[-300:]}"}
    items = verdict.get("items") or []
    # "n/a" items leave the denominator; "unclear" counts as a fail.
    verdict["score"] = sum(i.get("verdict") == "pass" for i in items)
    verdict["of"] = sum(i.get("verdict") != "n/a" for i in items)
    verdict["rubric_sha"] = hashlib.sha256(rubric.encode()).hexdigest()[:12]
    verdict["judge_model"] = model
    json.dump(verdict, open(os.path.join(run, "judge.json"), "w"), indent=1)
    return res["task"], verdict


runs = sorted(glob.glob(os.path.join(out, "runs", "*")))
with ThreadPoolExecutor(max_workers=4) as pool:
    results = [r for r in pool.map(judge, runs) if r]
print(f"judged {len(results)} runs")
