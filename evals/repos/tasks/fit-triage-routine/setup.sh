#!/usr/bin/env bash
# An incident runbook that on-call engineers walk through with an AI assistant.
set -e
mkdir -p docs
cat > docs/incident-triage.md <<'S'
# Incident triage

1. Pull the last 30 minutes of error logs for the affected service from Loki.
2. List deploys to that service in the last 24 hours from the GitHub deployments API.
3. Check the service's Grafana SLO dashboard and note which SLOs are burning.
4. Look up the owning team and current on-call in PagerDuty.
5. Decide the likely cause: bad deploy, dependency outage, load, or unknown.
6. Post a summary with the evidence and the likely cause to the incident Slack channel.
S
