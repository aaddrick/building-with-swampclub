#!/usr/bin/env bash
set -e
# Seed an existing deploy: a command/shell definition that runs the deploy
# script, and a workflow that calls it. The new automation would hook into this.
mkdir -p models/command/shell workflows scripts

cat > scripts/deploy.sh <<'EOF'
#!/usr/bin/env bash
# Placeholder for the real deploy script.
set -e
echo "deploying $1"
EOF
chmod +x scripts/deploy.sh

cat > models/command/shell/deploy-api.yaml <<'EOF'
type: command/shell
typeVersion: 2026.02.09.1
id: 2f486e6a-48ab-4f9d-b8ab-bbc26e8d982f
name: deploy-api
version: 1
tags:
  service: checkout-api
globalArguments: {}
methods:
  execute:
    arguments:
      run: ./scripts/deploy.sh checkout-api
EOF

cat > workflows/workflow-deploy-api.yaml <<'EOF'
id: 6b5c183a-91d8-40b1-9e8d-6e27f5e77615
name: deploy-api
description: Deploy checkout-api to production
tags:
  service: checkout-api
jobs:
  - name: deploy
    steps:
      - name: run-deploy
        description: Run the deploy script for checkout-api
        task:
          type: model_method
          modelIdOrName: deploy-api
          methodName: execute
version: 1
EOF

cat > README.md <<'EOF'
# ops

Production deploys for checkout-api run through the `deploy-api` workflow
(`swamp workflow run deploy-api`).

On-call is PagerDuty. The checkout-api service in PagerDuty is `PXK41QZ`.
EOF
