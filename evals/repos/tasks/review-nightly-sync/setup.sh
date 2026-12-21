#!/usr/bin/env bash
# A workflow and a behavior type with seven planted flaws (see rubric.md).
set -e
mkdir -p workflows extensions/models
cat > extensions/models/crm.ts <<'T'
import { z } from "npm:zod@4";
export const model = {
  type: "@acme/crm",
  version: "2026.12.01.1",
  globalArguments: z.object({ baseUrl: z.string() }),
  resources: {
    records: { schema: z.object({ count: z.number(), items: z.array(z.any()) }) },
    diff: { schema: z.object({ inSync: z.boolean(), missing: z.array(z.string()), stale: z.array(z.string()) }) },
  },
  methods: {
    pull: {
      arguments: z.object({ apiToken: z.string() }),
      execute: async (args, context) => {
        const items = await fetchAll(context.globalArgs.baseUrl, args.apiToken);
        return { dataHandles: [await context.writeResource("records", "current", { count: items.length, items })] };
      },
    },
    compare: {
      arguments: z.object({ desired: z.array(z.string()) }),
      execute: async (args, context) => {
        const diff = computeDiff(args.desired, context);
        return { dataHandles: [await context.writeResource("diff", "current", diff)] };
      },
    },
    push: { arguments: z.object({ apiToken: z.string() }), execute: async (args, context) => pushMissing(args, context) },
    delete_stale: { arguments: z.object({ apiToken: z.string() }), execute: async (args, context) => deleteStale(args, context) },
  },
};
T
cat > workflows/workflow-nightly-sync.yaml <<'Y'
id: 7d1f3c2e-9b4a-4e61-8c2d-5f0a1b2c3d4e
name: nightly-sync
description: Sync CRM records with the desired list every night and tell the team.
trigger:
  schedule: "0 2 * * *"
inputs:
  properties:
    apiToken:
      type: string
      description: CRM API token
    desired:
      type: array
      items: { type: string }
    ticketTitle:
      type: string
      description: Title of the ticket that asked for this sync
  required: [apiToken, desired]
jobs:
  - name: gather
    steps:
      - name: pull-eu
        task:
          type: model_method
          modelIdOrName: crm-main
          methodName: pull
          inputs: { apiToken: "${{ inputs.apiToken }}" }
      - name: pull-us
        task:
          type: model_method
          modelIdOrName: crm-main
          methodName: pull
          inputs: { apiToken: "${{ inputs.apiToken }}" }
  - name: reconcile
    dependsOn: [{ job: gather, condition: { type: succeeded } }]
    steps:
      - name: compare
        task:
          type: model_method
          modelIdOrName: crm-main
          methodName: compare
          inputs: { desired: "${{ inputs.desired }}" }
      - name: push-missing
        dependsOn: [{ step: compare, condition: { type: succeeded } }]
        task:
          type: model_method
          modelIdOrName: crm-main
          methodName: push
          inputs: { apiToken: "${{ inputs.apiToken }}" }
      - name: delete-stale
        dependsOn: [{ step: push-missing, condition: { type: succeeded } }]
        task:
          type: model_method
          modelIdOrName: crm-main
          methodName: delete_stale
          inputs: { apiToken: "${{ inputs.apiToken }}" }
  - name: report
    dependsOn: [{ job: reconcile, condition: { type: completed } }]
    steps:
      - name: notify
        guard: "${{ data.latest('crm-main', 'current').attributes.inSync == false }}"
        task:
          type: model_method
          modelIdOrName: command
          methodName: execute
          inputs:
            run: >-
              curl -s -X POST https://hooks.slack.example/T000/B000 -d "text=CRM sync done for ${{ inputs.ticketTitle }}"
version: 1
Y
