#!/usr/bin/env python3
"""Runs in the container after `claude plugin eval`, over the kept run directories.

    post_run.py <kept tmp dir> <results dir>

1. Opens the harness's sealed directories (mode 000) so they can be read.
2. Deletes every copy of the Swamp sign-in that the swamp wrapper made in a
   run's HOME. Those copies are expected; nothing else should hold the key.
3. Scans every other kept file for the Swamp key (its exact value), the Claude
   token (its exact value), and anything shaped like either. Hits are replaced
   with [REDACTED] and listed in secret-scan.json. Any hit is a pilot failure.
4. Runs swamp_checks.py on each kept workspace (a directory with .git/eval-case)
   and writes swamp-checks.jsonl.

Exit status 3 if any secret was found.
"""
import json
import os
import re
import subprocess
import sys

kept, out = sys.argv[1], sys.argv[2]
here = os.path.dirname(os.path.abspath(__file__))

for root, dirs, _ in os.walk(kept):
    for d in dirs:
        p = os.path.join(root, d)
        try:
            os.chmod(p, os.stat(p).st_mode | 0o700)
        except OSError:
            pass

removed = []
for root, dirs, files in os.walk(kept):
    if root.endswith(os.path.join(".config", "swamp")):
        for f in files:
            if f in ("auth.json", "auth_verified.json"):
                os.remove(os.path.join(root, f))
                removed.append(os.path.relpath(os.path.join(root, f), kept))

literals = []
try:
    literals.append(json.load(open("/run/swamp-auth/auth.json"))["apiKey"])
except (OSError, ValueError, KeyError):
    pass
if os.environ.get("CLAUDE_CODE_OAUTH_TOKEN"):
    literals.append(os.environ["CLAUDE_CODE_OAUTH_TOKEN"])
secret = re.compile("|".join([re.escape(x) for x in literals if x] + [
    r"sk-ant-[A-Za-z0-9_\-]{20,}",
    r"\bswamp_(?:org_)?[A-Za-z0-9]{24,}",
]))

hits = {}
for root, _, files in os.walk(kept):
    for f in files:
        p = os.path.join(root, f)
        try:
            os.chmod(p, os.stat(p).st_mode | 0o600)
            text = open(p, encoding="utf-8").read()
        except (OSError, UnicodeDecodeError):
            continue
        clean, n = secret.subn("[REDACTED]", text)
        if n:
            open(p, "w", encoding="utf-8").write(clean)
            hits[os.path.relpath(p, kept)] = n

json.dump({"signin_copies_removed": removed, "secret_hits": hits},
          open(os.path.join(out, "secret-scan.json"), "w"), indent=1)
print(f"post_run: removed {len(removed)} sign-in copies; secret hits in {len(hits)} files")

checks = open(os.path.join(out, "swamp-checks.jsonl"), "w")
for root, dirs, files in os.walk(kept):
    marker = os.path.join(root, ".git", "eval-case")
    if os.path.isfile(marker):
        case = open(marker).read().strip()
        r = subprocess.run([sys.executable, os.path.join(here, "swamp_checks.py"), case, root],
                           capture_output=True, text=True)
        checks.write(r.stdout or json.dumps({"workspace": root, "case": case, "error": r.stderr[-800:]}) + "\n")
        dirs[:] = []
checks.close()
print(f"post_run: swamp checks written to {os.path.join(out, 'swamp-checks.jsonl')}")
sys.exit(3 if hits else 0)
