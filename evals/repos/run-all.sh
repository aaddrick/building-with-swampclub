#!/usr/bin/env bash
# Repo tasks: real repos at the parent of a real fix, an issue-style prompt, and
# the fix's own tests (or a schema check) as the grade. Runs inside the
# container; evals/container/run.sh starts it with EVAL_SUITE=repos.
#
#   run-all.sh <plugin dir> <results dir>
#
# Unlike `claude plugin eval`, each run is a plain `claude -p` in a fresh HOME,
# so Claude Code loads what a user's would: the skills `swamp repo upgrade` or
# `swamp repo init` installs into ~/.claude/skills, the repo's own CLAUDE.md and
# .claude settings, and, in the `this` arm only, our plugin via --plugin-dir.
#
#   EVAL_PLUGIN     this | official
#   EVAL_TASKS      space-separated task names (default: all)
#   EVAL_RUNS       runs per task (default 1)
#   EVAL_JOBS       runs at once (default 4)
#   EVAL_PROMPT_PREFIX  text put before every prompt (diagnostics only, e.g.
#                   forcing a skill to load)
#   EVAL_REFERENCE  base | fix: no agent; check the verifier fails on the base
#                   commit and passes with the upstream fix applied
set -euo pipefail
plugin_dir=$1 out=$2
here=$(cd "$(dirname "$0")" && pwd)
# EVAL_TASKS also takes globs, e.g. 'fit-*'.
tasks=$(cd "$here/tasks" && for g in ${EVAL_TASKS:-*}; do ls -d $g; done | sort -u)
runs=${EVAL_RUNS:-1}
mkdir -p "$out/runs" /k/cache

# One partial clone per repo, before anything runs in parallel. Runs never see
# these: each workspace is a fresh one-commit repo made from the base tree, so
# the fix is not in its history, and the sandbox denies reads of /k/cache.
for t in $tasks; do
  ( . "$here/tasks/$t/task.env"
    [ "$REPO" = none ] && exit 0
    c=/k/cache/$(echo "$REPO" | tr '/:' '__')
    [ -d "$c" ] || git clone -q --bare --filter=blob:none "$REPO" "$c"
    git -C "$c" cat-file -e "$BASE^{commit}" 2>/dev/null || git -C "$c" fetch -q origin "$BASE" "$FIX" )
done

for t in $tasks; do for i in $(seq 1 "$runs"); do echo "$t $i"; done; done |
  xargs -P "${EVAL_JOBS:-4}" -L 1 bash "$here/run-one.sh" "$plugin_dir" "$out" || true

python3 "$here/judge.py" "$out" || true
python3 "$here/report.py" "$out"
