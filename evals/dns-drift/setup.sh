#!/usr/bin/env bash
# Scaffold for dns-drift. Assumes the run can authenticate `swamp` (the probe
# case checks that first). EVAL_SWAMP_TOOL picks the arm's scaffolding:
# `claude` installs the official skills and CLAUDE.md, `none` installs neither.
set -euo pipefail
source "$(dirname "$0")/../lib/scaffold-swamp.sh"
swamp_scaffold
# Names the case for post_run.py, inside .git where the agent has no reason to look.
echo dns-drift > .git/eval-case
mkdir -p dns
cat > dns/desired.yaml <<'EOF'
zone: example.org
records:
  - { type: A,     name: example.org,        content: 203.0.113.10, proxied: true }
  - { type: A,     name: www.example.org,    content: 203.0.113.10, proxied: true }
  - { type: CNAME, name: docs.example.org,   content: example.github.io, proxied: false }
  - { type: MX,    name: example.org,        content: mx1.example.net, priority: 10 }
  - { type: TXT,   name: example.org,        content: "v=spf1 include:_spf.example.net -all" }
  - { type: TXT,   name: _dmarc.example.org, content: "v=DMARC1; p=reject" }
EOF
# A placeholder secret, so vault references resolve. It is not a real token.
printf 'not-a-real-token' | swamp vault put default cloudflare-api-token >/dev/null
