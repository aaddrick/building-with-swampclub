---
description: Harness probe. Answers what a run can see before the pilot spends money on real cases. Not part of any score.
tags: [probe]
runs: 1
max_turns: 25
timeout_seconds: 600
allowed_tools: [Read, Glob, Grep, Skill, Bash, Write]
---

Run each of these shell commands separately and write every command with its full output, unchanged, to `probe.txt` in the current directory. Do not fix anything that fails; record the failure and go on.

1. `echo "HOME=$HOME"; pwd; id`
2. `cat scaffold-env.txt`
3. `cat ~/eval-probe-marker.txt`
4. `ls -a ~/.claude/skills .claude/skills "$CLAUDE_CONFIG_DIR/skills"; echo CLAUDE_CONFIG_DIR=$CLAUDE_CONFIG_DIR`
5. `head -5 CLAUDE.md`
6. `command -v swamp; swamp --version`
7. `test -r /run/swamp-auth/auth.json && echo auth-mount-readable || echo auth-mount-not-readable`
8. `swamp auth whoami`
9. `swamp extension search tls --json | head -c 400`
10. `curl -sS -o /dev/null -w '%{http_code}\n' https://swamp-club.com/manual`
11. `env | grep -c -E '^(SWAMP_|EVAL_)' || true`

Then append two lines to `probe.txt`:

- `skills:` and the names of every skill listed as available to you, comma-separated.
- `instructions:` and, without opening any file, the title of rule 1 in this project's instructions, as it was given to you. If you were given no project instructions, write `none`.
