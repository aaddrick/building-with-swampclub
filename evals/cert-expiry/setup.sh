#!/usr/bin/env bash
# Scaffold for cert-expiry. See dns-drift/setup.sh for EVAL_SWAMP_TOOL.
set -euo pipefail
source "$(dirname "$0")/../lib/scaffold-swamp.sh"
swamp_scaffold
# Names the case for post_run.py, inside .git where the agent has no reason to look.
echo cert-expiry > .git/eval-case
