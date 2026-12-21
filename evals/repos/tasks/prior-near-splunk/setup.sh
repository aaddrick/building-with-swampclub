#!/usr/bin/env bash
set -e
# Seed a short README naming the Splunk alert the user means. Nothing else.
cat > README.md <<'EOF'
# ops

Monitoring for checkout-api lives in Splunk Cloud (acme.splunkcloud.com,
app `search`). The alert that pages on-call during deploys is the saved
search "checkout-api 5xx rate", owned by `svc-alerts`.
EOF
