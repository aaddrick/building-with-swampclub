#!/usr/bin/env bash
# The scaffold-story workflow (found by its name, since a fix may rename the
# file) has a UUID id, and swamp loads it without skipping it.
set -e
python3 - <<'P'
import glob, sys, uuid, yaml
fails = []
found = [f for f in glob.glob("redmine-kanban/**/*.y*ml", recursive=True)
         if isinstance(d := yaml.safe_load(open(f)), dict) and d.get("name") == "@webframp/scaffold-story"]
if len(found) != 1: print(f"want one @webframp/scaffold-story workflow, found {found}"); sys.exit(1)
w = yaml.safe_load(open(found[0])); print(f"workflow file: {found[0]}")
try: uuid.UUID(str(w.get("id")))
except ValueError: fails.append(f"id {w.get('id')!r} is not a UUID")
print("\n".join(fails) or "id ok"); sys.exit(1 if fails else 0)
P
cd redmine-kanban
out=$(swamp workflow validate 2>&1); echo "$out"
! grep -qi "scaffold-story.*\(skip\|invalid\)\|\(skip\|invalid\).*scaffold-story" <<<"$out"
swamp workflow validate @webframp/scaffold-story
