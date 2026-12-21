#!/usr/bin/env bash
# Trigger case: a Swamp repo with the arm's CLAUDE.md, nothing else.
set -euo pipefail
source "$(dirname "$0")/../../lib/scaffold-swamp.sh"
swamp_scaffold
