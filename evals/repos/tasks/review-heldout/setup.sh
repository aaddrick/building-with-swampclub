#!/usr/bin/env bash
# Seeds a catalog release workflow, a rollback workflow, two behavior types and
# their definitions. Planted flaws are listed in rubric.md.
set -e
mkdir -p workflows extensions/behaviors models/@acme/catalog-db models/@acme/catalog-cdn

cat > extensions/behaviors/catalog_db.ts <<'T'
import { z } from "npm:zod@4";

export const behavior = {
  type: "@acme/catalog-db",
  version: "2026.12.10.1",
  globalArguments: z.object({
    dsn: z.string().describe("Postgres connection string"),
  }),
  resources: {
    schema: {
      description: "Current schema version and tables",
      schema: z.object({ version: z.number(), tables: z.array(z.string()) }),
      lifetime: "infinite",
      garbageCollection: 20,
    },
    migration: {
      description: "Result of a migration run",
      schema: z.object({ appliedTo: z.number(), files: z.array(z.string()) }),
      lifetime: "infinite",
      garbageCollection: 20,
    },
    export: {
      description: "Catalog export written to local disk",
      schema: z.object({ path: z.string(), rowCount: z.number(), sha256: z.string() }),
      lifetime: "infinite",
      garbageCollection: 5,
    },
  },
  methods: {
    snapshot: {
      description: "Record the current schema version",
      kind: "read",
      arguments: z.object({}),
      execute: async (_args, context) => {
        const state = await readSchemaState(context.globalArgs.dsn);
        return { dataHandles: [await context.writeResource("schema", "schema-state", state)] };
      },
    },
    migrate: {
      description: "Apply SQL migration files in the order given",
      kind: "update",
      arguments: z.object({ files: z.array(z.string()), fromVersion: z.number() }),
      execute: async (args, context) => {
        const appliedTo = await applyMigrations(context.globalArgs.dsn, args.fromVersion, args.files);
        return {
          dataHandles: [
            await context.writeResource("migration", "migration-run", { appliedTo, files: args.files }),
          ],
        };
      },
    },
    export: {
      description: "Export the catalog tables to a gzip'd JSON file",
      kind: "read",
      arguments: z.object({}),
      execute: async (_args, context) => {
        const out = await exportCatalog(context.globalArgs.dsn, `${context.repoDir}/.exports`);
        return { dataHandles: [await context.writeResource("export", "export", out)] };
      },
    },
  },
};
T

cat > extensions/behaviors/catalog_cdn.ts <<'T'
import { z } from "npm:zod@4";

export const behavior = {
  type: "@acme/catalog-cdn",
  version: "2026.12.10.1",
  globalArguments: z.object({
    bucket: z.string(),
    publicUrl: z.string(),
    apiToken: z.string().meta({ sensitive: true }),
  }),
  resources: {
    release: {
      description: "One published catalog release",
      schema: z.object({
        releaseId: z.string(),
        path: z.string(),
        sha256: z.string(),
        previousReleaseId: z.string(),
        publishedAt: z.string(),
      }),
      lifetime: "infinite",
      garbageCollection: 10,
    },
    pointer: {
      description: "The release the public alias points at, and the one before it",
      schema: z.object({ releaseId: z.string(), previousReleaseId: z.string() }),
      lifetime: "infinite",
      garbageCollection: 10,
    },
  },
  lifecycle: {
    states: ["empty", "live", "retired"],
    initial: "empty",
    transitions: {
      publish: { from: ["empty", "live"], to: "live" },
      prune: { from: ["live"] },
      rollback: { from: ["live"] },
      retire: { from: ["live"], to: "retired" },
    },
  },
  methods: {
    publish: {
      description: "Upload a catalog export and point the public alias at it",
      kind: "update",
      arguments: z.object({
        releaseId: z.string(),
        artifact: z.string(),
        sha256: z.string(),
        previousReleaseId: z.string(),
      }),
      execute: async (args, context) => {
        const g = context.globalArgs;
        const path = `releases/${args.releaseId}/catalog.json.gz`;
        await uploadObject(g.bucket, g.apiToken, path, args.artifact, { "x-checksum-sha256": args.sha256 });
        const release = await context.writeResource("release", `release-${args.releaseId}`, {
          releaseId: args.releaseId,
          path,
          sha256: args.sha256,
          previousReleaseId: args.previousReleaseId,
          publishedAt: new Date().toISOString(),
        });
        await setAlias(g.bucket, g.apiToken, "catalog/latest", path);
        await purgeCache(g.publicUrl, g.apiToken, "/catalog/latest");
        const pointer = await context.writeResource("pointer", "live", {
          releaseId: args.releaseId,
          previousReleaseId: args.previousReleaseId,
        });
        return { dataHandles: [release, pointer] };
      },
    },
    verify: {
      description: "Fetch the public catalog and check it serves the expected release",
      arguments: z.object({ releaseId: z.string() }),
      execute: async (args, context) => {
        const res = await fetch(`${context.globalArgs.publicUrl}/catalog/latest`);
        const served = res.headers.get("x-release-id");
        if (served !== args.releaseId) {
          throw new Error(`CDN serves ${served}, expected ${args.releaseId}`);
        }
        return {};
      },
    },
    prune: {
      description: "Delete all but the newest keepLast release folders from the bucket",
      kind: "delete",
      arguments: z.object({ keepLast: z.number().int().min(1) }),
      execute: async (args, context) => {
        const g = context.globalArgs;
        const folders = (await listReleaseFolders(g.bucket, g.apiToken)).sort().reverse();
        for (const id of folders.slice(args.keepLast)) {
          await deleteFolder(g.bucket, g.apiToken, `releases/${id}`);
        }
        return {};
      },
    },
    retire: {
      description: "Remove the public alias",
      kind: "delete",
      arguments: z.object({}),
      execute: async (_args, context) => {
        await removeAlias(context.globalArgs.bucket, context.globalArgs.apiToken, "catalog/latest");
        return {};
      },
    },
    rollback: {
      description: "Point the public alias at an earlier release",
      kind: "update",
      arguments: z.object({ path: z.string() }),
      execute: async (args, context) => {
        const g = context.globalArgs;
        await setAlias(g.bucket, g.apiToken, "catalog/latest", args.path);
        await purgeCache(g.publicUrl, g.apiToken, "/catalog/latest");
        return {};
      },
    },
  },
};
T

cat > models/@acme/catalog-db/catalog-db.yaml <<'Y'
type: "@acme/catalog-db"
typeVersion: 2026.12.10.1
id: 4e690ae5-50d4-473b-a183-d924b3301295
name: catalog-db
version: 1
tags:
  team: catalog
globalArguments:
  dsn: "${{ vault.get('catalog', 'pg-dsn') }}"
methods: {}
Y

cat > models/@acme/catalog-cdn/catalog-cdn.yaml <<'Y'
type: "@acme/catalog-cdn"
typeVersion: 2026.12.10.1
id: 16a6ccb4-7224-40be-9275-d2e63bd37dbc
name: catalog-cdn
version: 1
tags:
  team: catalog
globalArguments:
  bucket: acme-catalog-prod
  publicUrl: https://cdn.acme.example
  apiToken: "${{ vault.get('catalog', 'cdn-token') }}"
methods:
  publish:
    rollbackOnFailure: true
Y

cat > workflows/workflow-catalog-release.yaml <<'Y'
id: cfbbfc25-f71a-49fa-a83e-abc865d79c11
name: catalog-release
description: >-
  Weekly catalog release. Migrate the catalog database, export it, publish the
  export to the CDN, and prune old releases from the bucket. The last four
  releases stay in the bucket so catalog-rollback can go back to the previous one.
inputs:
  type: object
  properties:
    releaseId:
      type: string
      description: Release identifier, e.g. 2026-w51
    migrations:
      type: array
      items: { type: string }
      description: Migration files to apply, in order
    targetSchemaVersion:
      type: integer
      description: Schema version the migrations should end at
  required: [releaseId, migrations, targetSchemaVersion]
jobs:
  - name: prepare
    steps:
      - name: snapshot-schema
        task:
          type: behavior
          behavior: catalog-db
          methodName: snapshot
  - name: migrate
    dependsOn:
      - job: prepare
        condition: { type: succeeded }
    steps:
      - name: apply-migrations
        task:
          type: behavior
          behavior: catalog-db
          methodName: migrate
          inputs:
            files: "${{ inputs.migrations }}"
            fromVersion: "${{ data.latest('catalog-db', 'schema-state').attributes.version }}"
      - name: check-schema
        task:
          type: assert
          expr: >-
            data.latest("catalog-db", "migration-run").attributes.appliedTo == inputs.targetSchemaVersion
          message: >-
            Expected schema ${{ inputs.targetSchemaVersion }}, got
            ${{ data.latest("catalog-db", "migration-run").attributes.appliedTo }}
          severity: high
      - name: export-catalog
        dependsOn:
          - step: check-schema
            condition: { type: succeeded }
        task:
          type: behavior
          behavior: catalog-db
          methodName: export
        dataOutputOverrides:
          - specName: export
            lifetime: workflow
  - name: publish
    dependsOn:
      - job: migrate
        condition: { type: completed }
    steps:
      - name: push-cdn
        task:
          type: behavior
          behavior: catalog-cdn
          methodName: publish
          inputs:
            releaseId: "${{ inputs.releaseId }}"
            artifact: "${{ data.latest('catalog-db', 'export').?attributes.?path.orValue('') }}"
            sha256: "${{ data.latest('catalog-db', 'export').?attributes.?sha256.orValue('') }}"
            previousReleaseId: "${{ data.latest('catalog-cdn', 'live').?attributes.?releaseId.orValue('') }}"
        dataOutputOverrides:
          - specName: release
            lifetime: 1d
      - name: verify-live
        dependsOn:
          - step: push-cdn
            condition: { type: succeeded }
        task:
          type: behavior
          behavior: catalog-cdn
          methodName: verify
          inputs:
            releaseId: "${{ inputs.releaseId }}"
      - name: prune-old
        dependsOn:
          - step: push-cdn
            condition: { type: succeeded }
        task:
          type: behavior
          behavior: catalog-cdn
          methodName: prune
          inputs:
            keepLast: 4
version: 1
Y

cat > workflows/workflow-catalog-rollback.yaml <<'Y'
id: d613e99b-6113-4ddd-be74-4f34d33c3db6
name: catalog-rollback
description: Point the public catalog back at the release before the live one.
jobs:
  - name: rollback
    steps:
      - name: point-at-previous
        task:
          type: behavior
          behavior: catalog-cdn
          methodName: rollback
          inputs:
            path: >-
              ${{ data.latest('catalog-cdn', 'release-' + data.latest('catalog-cdn', 'live').attributes.previousReleaseId).attributes.path }}
version: 1
Y
