#!/usr/bin/env bash
# Probe scaffold. Records what the scaffold sees, so the probe can compare it
# with what the agent sees. Writes only markers, plus one Swamp repo.
set -euo pipefail
{
  echo "scaffold HOME=$HOME"
  echo "scaffold EVAL_SWAMP_TOOL=${EVAL_SWAMP_TOOL:-<unset>}"
  echo "scaffold tool file=$(cat /tmp/eval-swamp-tool 2>/dev/null || echo '<none>')"
  echo "scaffold swamp-auth readable=$([ -r /run/swamp-auth/auth.json ] && echo yes || echo no)"
} > scaffold-env.txt
echo "marker written by the probe scaffold" > "$HOME/eval-probe-marker.txt"
echo "scaffold CLAUDE_CONFIG_DIR=${CLAUDE_CONFIG_DIR:-<unset>}" >> scaffold-env.txt
source "$(dirname "$0")/../lib/scaffold-swamp.sh"
if swamp_scaffold > scaffold-swamp-init.txt 2>&1; then
  echo "scaffold repo init=ok" >> scaffold-env.txt
else
  echo "scaffold repo init=failed" >> scaffold-env.txt
fi
echo probe > .git/eval-case
