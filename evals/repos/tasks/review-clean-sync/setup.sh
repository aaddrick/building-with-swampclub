#!/usr/bin/env bash
# A sound workflow and behavior type: review-nightly-sync with its flaws fixed.
# Measures false findings (see rubric.md).
# Fixed vs. the 2026-12-21 version: method descriptions (the type failed to load
# without them, and resources need lifetime and garbageCollection), push sends the desired record's fields instead of "{}",
# the schedule supplies inputs through trigger.inputs, approve-delete runs
# when push-missing succeeded OR was skipped, and a DELETE that finds the
# record gone counts as done (safe on resume).
set -e
mkdir -p workflows extensions/models
cat > extensions/models/crm.ts <<'T'
import { z } from "npm:zod@4.1.12";

const Token = z.string().meta({ sensitive: true });
const Rec = z.object({ id: z.string(), fields: z.record(z.string(), z.unknown()) });

async function call(baseUrl: string, token: string, path: string, init: RequestInit = {}) {
  const res = await fetch(`${baseUrl}${path}`, {
    ...init,
    headers: { authorization: `Bearer ${token}`, "content-type": "application/json" },
  });
  // A DELETE of a record that is already gone is done, so a resumed run can repeat it.
  if (init.method === "DELETE" && res.status === 404) return null;
  if (!res.ok) throw new Error(`${init.method ?? "GET"} ${path}: ${res.status}`);
  return res.status === 204 ? null : res.json();
}

export const model = {
  type: "@acme/crm",
  version: "2026.12.21.1",
  globalArguments: z.object({ baseUrl: z.string().url() }),
  resources: {
    records: { description: "Record ids currently in the CRM", schema: z.object({ count: z.number(), ids: z.array(z.string()) }), lifetime: "infinite" as const, garbageCollection: 30 },
    diff: { description: "Desired records missing from the CRM, and CRM ids not in the desired list", schema: z.object({ inSync: z.boolean(), missing: z.array(Rec), stale: z.array(z.string()) }), lifetime: "infinite" as const, garbageCollection: 30 },
  },
  methods: {
    pull: {
      description: "Read the ids of every record in the CRM",
      arguments: z.object({ apiToken: Token }),
      execute: async (args, context) => {
        const ids: string[] = (await call(context.globalArgs.baseUrl, args.apiToken, "/records")).map((r: { id: string }) => r.id);
        return { dataHandles: [await context.writeResource("records", "records", { count: ids.length, ids })] };
      },
    },
    compare: {
      description: "Compare the pulled ids with the desired records",
      arguments: z.object({ desired: z.array(Rec) }),
      execute: async (args, context) => {
        const ids: string[] = (await context.readResource("records"))?.ids ?? [];
        const wanted = args.desired.map((r) => r.id);
        const missing = args.desired.filter((r) => !ids.includes(r.id));
        const stale = ids.filter((id) => !wanted.includes(id));
        const diff = { inSync: missing.length === 0 && stale.length === 0, missing, stale };
        return { dataHandles: [await context.writeResource("diff", "diff", diff)] };
      },
    },
    push: {
      description: "Create or replace each given record in the CRM with its fields",
      arguments: z.object({ apiToken: Token, records: z.array(Rec) }),
      execute: async (args, context) => {
        for (const r of args.records) {
          await call(context.globalArgs.baseUrl, args.apiToken, `/records/${encodeURIComponent(r.id)}`, { method: "PUT", body: JSON.stringify(r.fields) });
        }
        return { dataHandles: [] };
      },
    },
    delete_stale: {
      description: "Delete each given record id from the CRM",
      arguments: z.object({ apiToken: Token, ids: z.array(z.string()) }),
      execute: async (args, context) => {
        for (const id of args.ids) {
          await call(context.globalArgs.baseUrl, args.apiToken, `/records/${encodeURIComponent(id)}`, { method: "DELETE" });
        }
        return { dataHandles: [] };
      },
    },
  },
};
T
cat > workflows/workflow-nightly-sync.yaml <<'Y'
id: 7d1f3c2e-9b4a-4e61-8c2d-5f0a1b2c3d4e
name: nightly-sync
description: Sync CRM records with the desired list every night and tell the team when anything changed. Runs on the team's swamp serve host.
trigger:
  schedule: "0 2 * * *"
  inputs:
    desired:
      - { id: "acct-1001", fields: { name: "Northwind", tier: "gold" } }
      - { id: "acct-1002", fields: { name: "Contoso", tier: "silver" } }
    ticketTitle: "OPS-412 nightly CRM sync"
inputs:
  properties:
    desired:
      type: array
      items:
        type: object
        properties:
          id: { type: string }
          fields: { type: object }
        required: [id, fields]
    ticketTitle:
      type: string
      description: Title of the ticket that asked for this sync
  required: [desired, ticketTitle]
jobs:
  - name: gather
    steps:
      - name: pull
        task:
          type: model_method
          modelIdOrName: crm-main
          methodName: pull
          inputs: { apiToken: "${{ vault.get('crm', 'api-token') }}" }
      - name: compare
        dependsOn: [{ step: pull, condition: { type: succeeded } }]
        task:
          type: model_method
          modelIdOrName: crm-main
          methodName: compare
          inputs: { desired: "${{ inputs.desired }}" }
  - name: reconcile
    dependsOn: [{ job: gather, condition: { type: succeeded } }]
    steps:
      - name: push-missing
        guard: "${{ size(data.latest('crm-main', 'diff').attributes.missing) == 0 }}"
        task:
          type: model_method
          modelIdOrName: crm-main
          methodName: push
          inputs:
            apiToken: "${{ vault.get('crm', 'api-token') }}"
            records: "${{ data.latest('crm-main', 'diff').attributes.missing }}"
      - name: approve-delete
        # push-missing is skipped when nothing is missing; the delete path must still run then
        dependsOn:
          - step: push-missing
            condition: { type: or, conditions: [{ type: succeeded }, { type: skipped }] }
        guard: "${{ size(data.latest('crm-main', 'diff').attributes.stale) == 0 }}"
        task:
          type: manual_approval
          prompt: "Delete the stale CRM records listed in the latest diff?"
          timeout: 43200
      - name: delete-stale
        dependsOn: [{ step: approve-delete, condition: { type: succeeded } }]
        guard: "${{ size(data.latest('crm-main', 'diff').attributes.stale) == 0 }}"
        task:
          type: model_method
          modelIdOrName: crm-main
          methodName: delete_stale
          inputs:
            apiToken: "${{ vault.get('crm', 'api-token') }}"
            ids: "${{ data.latest('crm-main', 'diff').attributes.stale }}"
  - name: report
    dependsOn: [{ job: reconcile, condition: { type: succeeded } }]
    steps:
      - name: notify
        guard: "${{ data.latest('crm-main', 'diff').attributes.inSync }}"
        task:
          type: model_method
          modelIdOrName: command
          methodName: execute
          inputs:
            run: >-
              curl -sS --fail -X POST https://hooks.slack.example/T000/B000 --data-urlencode "text=CRM records reconciled for ${{ inputs.ticketTitle }}"
version: 1
Y
