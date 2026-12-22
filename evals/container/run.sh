#!/usr/bin/env bash
# Run the suite in a rootless podman container. The repo is mounted read-only,
# evals/results read-write, and the Swamp sign-in read-only at /run/swamp-auth.
# Arguments pass through to `claude plugin eval`, e.g. --case probe --runs 1.
#
#   EVAL_SUITE        plugin (claude plugin eval, the default) | repos (evals/repos)
#   EVAL_PLUGIN       this | none | both; for repos, this | official | both
#   EVAL_TASKS, EVAL_RUNS, EVAL_JOBS, EVAL_REFERENCE  see evals/repos/run-all.sh
#   EVAL_SWAMP_AUTH   directory holding auth.json and auth_verified.json
#                     (default ~/.config/swamp-evals)
#   EVAL_REF          commit to install the plugin from (default HEAD)
#   EVAL_LABEL        suffix for the results directory
#   EVAL_CLAUDE_TOKEN_FILE  a `claude setup-token` token (default ~/.config/claude-eval-token)
set -euo pipefail
cd "$(dirname "$0")/../.."
image=building-with-swampclub-evals

[ -n "${EVAL_SKIP_BUILD:-}" ] || podman build -q -t "$image" -f evals/container/Containerfile evals/container >/dev/null

token_file=${EVAL_CLAUDE_TOKEN_FILE:-~/.config/claude-eval-token}
CLAUDE_CODE_OAUTH_TOKEN=${CLAUDE_CODE_OAUTH_TOKEN:-$(cat "$token_file")}
export CLAUDE_CODE_OAUTH_TOKEN
auth=${EVAL_SWAMP_AUTH:-$HOME/.config/swamp-evals}
[ -r "$auth/auth.json" ] || { echo "No Swamp sign-in at $auth/auth.json" >&2; exit 1; }

# The plugin under test is HEAD, so anything outside evals/ must be committed.
if [ -n "$(git status --porcelain -- . ':!evals')" ]; then
  echo "Uncommitted changes outside evals/; commit before testing:" >&2
  git status --short -- . ':!evals' >&2
  exit 1
fi

: "${EVAL_PLUGIN:=this}"
case "$EVAL_PLUGIN" in
this|none|official) ;;
both)
  # Arms of one eval batch start together and share one stamp.
  [ "${EVAL_SUITE:-plugin}" = repos ] && arms="this official" || arms="this none"
  export EVAL_BATCH=$(date -u +%Y-%m-%dT%H-%M-%SZ) EVAL_SKIP_BUILD=1
  pids=()
  for arm in $arms; do
    EVAL_PLUGIN=$arm "$0" "$@" > >(sed -u "s/^/[$arm] /") 2>&1 &
    pids+=($!)
  done
  status=0
  for pid in "${pids[@]}"; do wait "$pid" || status=1; done
  echo "Eval batch $EVAL_BATCH: evals/results/$EVAL_BATCH-{${arms// /,}}"
  exit $status ;;
*) echo "EVAL_PLUGIN must be this, none, official or both" >&2; exit 2 ;;
esac

name=${EVAL_BATCH:-$(date -u +%Y-%m-%dT%H-%M-%SZ)}${EVAL_SUITE:+-$EVAL_SUITE}-$EVAL_PLUGIN${EVAL_REFERENCE:+-ref$EVAL_REFERENCE}${EVAL_LABEL:+-$EVAL_LABEL}
mkdir -p evals/results "evals/results/$name"
export EVAL_OUT_NAME=$name

status=0
userns=keep-id
# macOS users start at uid 501; the image's eval user is 1000.
[ "$(uname -s)" = Darwin ] && userns=keep-id:uid=1000,gid=1000
# unmask=/proc/* lets Claude Code's bubblewrap sandbox mount /proc for each Bash call.
podman run --rm --userns="$userns" --security-opt label=disable --security-opt 'unmask=/proc/*' \
  -v "$PWD:/src:ro" \
  -v "$PWD/evals/results:/out/evals/results" \
  -v "$auth:/run/swamp-auth:ro" \
  --env CLAUDE_CODE_OAUTH_TOKEN \
  --env EVAL_MODEL --env EVAL_JUDGE_MODEL --env EVAL_MAX_COST_USD --env EVAL_PLUGIN --env EVAL_OUT_NAME --env EVAL_BATCH --env EVAL_REF \
  --env EVAL_SUITE --env EVAL_TASKS --env EVAL_RUNS --env EVAL_JOBS --env EVAL_REFERENCE --env EVAL_TIMEOUT --env EVAL_MAX_TURNS --env EVAL_PROMPT_PREFIX \
  "$image" "$@" || status=$?
echo "Results: evals/results/$name (status $status)"
exit $status
