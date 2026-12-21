#!/usr/bin/env bash
# Runs inside the container: installs the arm's plugin, runs the suite with
# `claude plugin eval`, then runs Swamp's own checks on the kept workspaces and
# removes the copied sign-in from them.
#
# EVAL_PLUGIN picks the arm: `this` loads this repo's plugin, `none` loads no
# plugin. Both workspaces are made by `swamp repo init --tool claude`, as a user
# would, but a `claude plugin eval` run loads skills only from the plugin under
# test and does not read CLAUDE.md, so neither arm sees the official skills.
# evals/repos/ compares against them in real repos.
# Arguments pass through to `claude plugin eval`.
set -euo pipefail
: "${CLAUDE_CODE_OAUTH_TOKEN:?missing; start the container with evals/container/run.sh}"
: "${EVAL_OUT_NAME:?missing; start the container with evals/container/run.sh}"
[ -r /run/swamp-auth/auth.json ] || { echo "No Swamp sign-in mounted at /run/swamp-auth" >&2; exit 1; }

printf '{"hasCompletedOnboarding":true}\n' > ~/.claude.json
cd /out
# A short TMPDIR outside /tmp. Claude Code's sandbox puts Unix sockets under it,
# and a socket path over 108 bytes fails with "Failed to create bridge sockets".
# Under /tmp, the sandbox made the run's HOME and tmp read-only. Kept runs are
# copied to the results directory at the end.
export TMPDIR=/k
mkdir -p "$TMPDIR"
out=/out/evals/results/$EVAL_OUT_NAME

# Stage the repo at its committed state, without results or git. The plugin
# under test is exactly what HEAD holds; the cases come from the working tree,
# so an uncommitted case change is recorded by provenance, not hidden.
git config --global --add safe.directory /src
stage=/tmp/stage; mkdir -p "$stage"
# EVAL_REF picks another commit for the plugin under test (e.g. an older skill
# description); the cases still come from the working tree.
git -C /src archive "${EVAL_REF:-HEAD}" | tar -C "$stage" -xf -
rm -rf "$stage/evals"
tar -C /src --exclude=evals/results --exclude=evals/runs -cf - evals | tar -C "$stage" -xf -

case "${EVAL_SUITE:-plugin}:${EVAL_PLUGIN:-this}" in
  *:this) plugin=yes ;;
  plugin:none|repos:official) plugin=no ;;
  *) echo "EVAL_PLUGIN must be this or none (plugin suite), this or official (repos suite)" >&2; exit 2 ;;
esac
# The scaffold reads the tool from this file: EVAL_* variables do not reach it.
echo claude > /tmp/eval-swamp-tool

# The suite runs against a copy at a neutral path, so no arm sees a plugin's
# name in the sandbox's deny list (typesafe-jev lessons.md).
work=/tmp/plugin-under-test
mkdir -p "$work"
if [ "$plugin" = yes ]; then
  claude plugin marketplace add "$stage" >/dev/null
  claude plugin install building-with-swampclub@building-with-swampclub >/dev/null
  installed=$(ls -d ~/.claude/plugins/cache/building-with-swampclub/building-with-swampclub/*/ | tail -1)
  rm -rf "$installed/evals"
  cp -r "$installed/." "$work"
else
  # An empty plugin, so the suite still has a target.
  mkdir -p "$work/.claude-plugin"
  printf '{"name":"no-plugin","version":"0.0.0","description":"Baseline: no skills"}\n' > "$work/.claude-plugin/plugin.json"
fi
[ -f "$work/.claude-plugin/plugin.json" ] && cp "$work/.claude-plugin/plugin.json" "$out/plugin-under-test.json"
ls "$work/skills" 2>/dev/null > "$out/skills-under-test.txt" || true
cp -r "$stage/evals" "$work/evals"
git -C /src rev-parse "${EVAL_REF:-HEAD}" > "$out/commit.txt"
/opt/swamp/bin/swamp --version > "$out/swamp-version.txt"

# The repo suite runs plain `claude -p` sessions in cloned repos instead.
if [ "${EVAL_SUITE:-plugin}" = repos ]; then
  status=0
  bash "$stage/evals/repos/run-all.sh" "$work" "$out" || status=$?
  python3 "$stage/evals/lib/post_run.py" "$out/runs" "$out" || status=$?
  exit $status
fi

# Domains also set the Bash sandbox's network allowlist. The pilot's first batch
# found swamp extension pulls blocked: packages come from storage.googleapis.com,
# and bundling fetches from registry.npmjs.org and jsr.io. Swamp's telemetry goes
# to telemetry.swamp-club.com.
status=0
claude plugin eval "$work" --trust-plugin --ablation none --scaffold --keep-temp --output-dir "$out" \
  --model "${EVAL_MODEL:-claude-sonnet-5}" \
  --judge-model "${EVAL_JUDGE_MODEL:-claude-opus-5-5}" \
  --allow-tools Bash Write Edit WebSearch WebFetch \
    "WebFetch(domain:swamp-club.com)" "WebFetch(domain:github.com)" "WebFetch(domain:raw.githubusercontent.com)" \
    "WebFetch(domain:storage.googleapis.com)" "WebFetch(domain:artifacts.swamp-club.com)" \
    "WebFetch(domain:telemetry.swamp-club.com)" \
    "WebFetch(domain:registry.npmjs.org)" "WebFetch(domain:jsr.io)" \
  --threshold 0 --no-publish --max-cost-usd "${EVAL_MAX_COST_USD:-25}" \
  "$@" || status=$?

# Swamp's own checks on each kept workspace, with the same pinned binary, then
# the sign-in copies come out of every kept HOME.
python3 /tmp/stage/evals/lib/post_run.py "$TMPDIR" "$out" || status=$?
cp -a "$TMPDIR" "$out/kept"
exit $status
