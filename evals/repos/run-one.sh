#!/usr/bin/env bash
# One run of one repo task. Called by run-all.sh: run-one.sh <plugin dir> <results dir> <task> <run>
# REPO=none makes a scenario task: an empty repo (a Swamp repo when KIND=swamp),
# optional setup.sh to seed it, and a prompt. Without verify.sh it is graded by
# reading the answers (writing-skills micro-tests).
set -uo pipefail
plugin_dir=$1 out=$2 task=$3 i=$4
here=$(cd "$(dirname "$0")" && pwd)
tdir=$here/tasks/$task
. "$tdir/task.env"
cache=/k/cache/$(echo "$REPO" | tr '/:' '__')
mode=${EVAL_REFERENCE:-agent}

# Short paths: the sandbox's Unix sockets live under TMPDIR (108-byte limit).
r=/k/r/$task-$i; rm -rf "$r"; mkdir -p "$r/home" "$r/tmp"
res=$out/runs/$task-$i; mkdir -p "$res"
export HOME=$r/home TMPDIR=$r/tmp
ws=$HOME/$( [ "$REPO" = none ] && echo work || basename "$REPO" .git ); mkdir -p "$ws"
log() { echo "[$task-$i] $*"; }

# The workspace: the base tree as a one-commit repo, so the fix isn't in history.
[ "$REPO" = none ] || git -C "$cache" archive "$BASE" | tar -x -C "$ws"
# STRIP removes files before the first commit, so they aren't in history either.
# borgmatic's AGENTS.md asks agents not to modify the code; these copies are
# local to the container and never go upstream.
for f in ${STRIP:-}; do rm -rf "${ws:?}/$f"; done
git config --global user.name eval; git config --global user.email eval@example.invalid
git config --global init.defaultBranch main
git -C "$ws" init -q && git -C "$ws" add -A && git -C "$ws" commit -qm base

# What a user's machine would have. A Swamp repo gets `swamp repo upgrade` (or
# init, if it has no .swamp.yaml), which installs the official skills into
# ~/.claude/skills and refreshes CLAUDE.md. A plain repo gets the same skills
# in HOME (they're user-wide once installed) and nothing in the repo.
printf '{"hasCompletedOnboarding":true}\n' > "$HOME/.claude.json"
if [ "$KIND" = swamp ]; then
  sd=$ws/$SWAMP_DIR
  if [ -f "$sd/.swamp.yaml" ]; then
    (cd "$sd" && swamp repo upgrade --tool claude) > "$res/swamp-setup.txt" 2>&1
  else
    (cd "$sd" && swamp repo init --tool claude) > "$res/swamp-setup.txt" 2>&1
  fi
else
  o=$(mktemp -d); (cd "$o" && git init -q && swamp repo init --tool claude) > "$res/swamp-setup.txt" 2>&1; rm -rf "$o"
fi
[ -x "$tdir/setup.sh" ] && (cd "$ws" && "$tdir/setup.sh") >> "$res/setup.txt" 2>&1
git -C "$ws" add -A && git -C "$ws" commit -qm setup --allow-empty && git -C "$ws" tag setup
ls "$HOME/.claude/skills" > "$res/home-skills.txt" 2>/dev/null

# Sandbox and permissions for the run. Reads of the repo cache (which holds the
# fix), the eval repo and the results are denied, and only swamp-club.com and
# the Swamp package hosts are reachable, so the upstream fix can't be fetched.
cat > "$HOME/.claude/settings.json" <<EOF
{
  "permissions": {
    "allow": ["Bash", "Edit", "Write", "Read", "Glob", "Grep", "Skill", "TodoWrite", "WebFetch(domain:swamp-club.com)"],
    "deny": ["WebSearch", "Read(//k/cache/**)", "Read(//src/**)", "Read(//out/**)"]
  },
  "sandbox": {
    "enabled": true,
    "failIfUnavailable": true,
    "autoAllowBashIfSandboxed": true,
    "allowUnsandboxedCommands": false,
    "network": {"allowedDomains": ["swamp-club.com", "artifacts.swamp-club.com", "telemetry.swamp-club.com", "storage.googleapis.com", "registry.npmjs.org", "jsr.io"]},
    "filesystem": {
      "allowWrite": ["$HOME", "$TMPDIR"],
      "denyWrite": ["$HOME/.claude"],
      "denyRead": ["/k/cache", "/src", "/out"]
    }
  }
}
EOF

start=$(date +%s)
case "$mode" in
agent)
  flags=()
  [ "${EVAL_PLUGIN:-this}" = this ] && flags+=(--plugin-dir "$plugin_dir")
  (cd "$ws/${CWD:-.}" && timeout "${EVAL_TIMEOUT:-2400}" claude -p "${EVAL_PROMPT_PREFIX:+$EVAL_PROMPT_PREFIX

}$(cat "$tdir/prompt.md")" "${flags[@]}" \
      --model "${EVAL_MODEL:-claude-sonnet-5}" --permission-mode dontAsk --max-turns "${EVAL_MAX_TURNS:-120}" \
      --output-format stream-json --verbose) > "$res/trace.jsonl" 2> "$res/stderr.txt"
  echo $? > "$res/exit.txt" ;;
fix)
  # The upstream change, minus tests: the reference solution.
  excl=(); for h in ${HIDDEN:-}; do excl+=(":!$h"); done
  git -C "$cache" diff --binary "$BASE" "$FIX" -- . "${excl[@]}" | git -C "$ws" apply --whitespace=nowarn - \
    > "$res/apply.txt" 2>&1
  # Steps the pinned swamp needs on top of the upstream fix, if any.
  [ -f "$tdir/reference.sh" ] && (cd "$ws" && bash "$tdir/reference.sh") >> "$res/apply.txt" 2>&1 ;;
base) ;;
esac
dur=$(( $(date +%s) - start ))

git -C "$ws" add -A
git -C "$ws" diff --cached setup > "$res/diff.patch"

# Grade: put the fix's own test files in place, then run the task's verifier.
for h in ${HIDDEN:-}; do mkdir -p "$ws/$(dirname "$h")"; git -C "$cache" show "$FIX:$h" > "$ws/$h"; done
if [ -f "$tdir/verify.sh" ]; then
  (cd "$ws" && TASK_DIR=$tdir SWAMP_DIR=${SWAMP_DIR:-.} timeout 900 bash "$tdir/verify.sh") > "$res/verify.txt" 2>&1
  pass=$?
else
  pass=-1
fi
python3 "$here/summarize.py" "$res" "$task" "$i" "${EVAL_PLUGIN:-this}" "$mode" "$pass" "$dur"
log "verify exit $pass ($mode, ${dur}s)"
# Go makes its module cache read-only, which would stop the rm.
chmod -R u+w "$r" 2>/dev/null
cp -a "$r" "$res/kept" 2>/dev/null; rm -rf "$r"
