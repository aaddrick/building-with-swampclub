#!/usr/bin/env bash
set -e

mkdir -p extensions/behaviors workflows \
  models/@edgeops/cert-issuer models/@edgeops/edge-cert models/command/shell

cat > extensions/behaviors/cert_issuer.ts <<'EOF'
import { z } from "npm:zod@4";

const Certificate = z.object({
  serial: z.string(),
  commonName: z.string(),
  notBefore: z.string(),
  notAfter: z.string(),
  pemPath: z.string(),
});

const Archive = z.object({
  serial: z.string(),
  archivedAt: z.string(),
  location: z.string(),
});

export const behavior = {
  type: "@edgeops/cert-issuer",
  version: "2026.11.30.1",

  globalArguments: z.object({
    commonName: z.string().describe("Certificate common name"),
    caUrl: z.string().describe("Internal CA issuing endpoint"),
    validityDays: z.number().int().describe("Requested certificate lifetime in days"),
    outputDir: z.string().describe("Directory the issued PEM bundle is written to"),
  }),

  resources: {
    certificate: {
      description: "The most recently issued certificate",
      schema: Certificate,
      lifetime: "infinite",
      garbageCollection: 12,
    },
    archive: {
      description: "Record of a certificate copied to the archive bucket",
      schema: Archive,
      lifetime: "infinite",
      garbageCollection: 24,
    },
  },

  methods: {
    issue: {
      description: "Request a new certificate from the internal CA",
      kind: "create",
      arguments: z.object({
        dryRun: z.boolean().describe("Validate the request without issuing"),
        caToken: z.string().describe("Bearer token for the CA API"),
      }),
      async execute(args: { dryRun: boolean; caToken: string }, context: any) {
        const g = context.globalArgs;
        const headers = {
          "content-type": "application/json",
          authorization: `Bearer ${args.caToken}`,
        };
        const request = JSON.stringify({ cn: g.commonName, days: g.validityDays });

        if (args.dryRun) {
          const res = await fetch(`${g.caUrl}/v1/validate`, { method: "POST", headers, body: request });
          if (!res.ok) throw new Error(`CA rejected request: ${res.status}`);
          context.logger.info(`dry run: CA accepted request for ${g.commonName}`);
          return {};
        }

        const res = await fetch(`${g.caUrl}/v1/issue`, { method: "POST", headers, body: request });
        if (!res.ok) throw new Error(`CA returned ${res.status}`);
        const body = await res.json();
        const pemPath = `${g.outputDir}/${g.commonName}-${body.serial}.pem`;
        await Deno.writeTextFile(pemPath, body.pem);

        const now = new Date();
        const handle = await context.writeResource("certificate", "current", {
          serial: body.serial,
          commonName: g.commonName,
          notBefore: now.toISOString(),
          notAfter: new Date(now.getTime() + g.validityDays * 86_400_000).toISOString(),
          pemPath,
        });
        return { dataHandles: [handle] };
      },
    },

    archive: {
      description: "Copy the current certificate to the archive bucket",
      kind: "action",
      arguments: z.object({
        bucket: z.string().describe("Archive bucket URI"),
      }),
      async execute(args: { bucket: string }, context: any) {
        const current = await context.readResource("current");
        if (!current) {
          context.logger.info("no current certificate yet; nothing to archive");
          return {};
        }
        const location = `${args.bucket}/${current.commonName}/${current.serial}.pem`;
        const cp = new Deno.Command("aws", { args: ["s3", "cp", current.pemPath, location] });
        const out = await cp.output();
        if (!out.success) throw new Error(new TextDecoder().decode(out.stderr));
        const handle = await context.writeResource("archive", "latest", {
          serial: current.serial,
          archivedAt: new Date().toISOString(),
          location,
        });
        return { dataHandles: [handle] };
      },
    },
  },
};
EOF

cat > extensions/behaviors/edge_cert.ts <<'EOF'
import { z } from "npm:zod@4";

const Installed = z.object({
  host: z.string(),
  serial: z.string(),
  path: z.string(),
  installedAt: z.string(),
});

export const behavior = {
  type: "@edgeops/edge-cert",
  version: "2026.11.30.1",

  globalArguments: z.object({
    certDir: z.string().describe("Directory HAProxy loads certificates from"),
    caUrl: z.string().describe("Internal CA endpoint serving issued bundles"),
    reloadDefinition: z.string().describe("Definition that reloads HAProxy on this host"),
  }),

  resources: {
    installed: {
      description: "Certificate installed on an edge node",
      schema: Installed,
      lifetime: "infinite",
      garbageCollection: 10,
    },
  },

  methods: {
    install: {
      description: "Install a certificate bundle on this edge node and reload HAProxy",
      kind: "update",
      arguments: z.object({
        host: z.string().describe("Edge node hostname"),
        serial: z.string().describe("Serial of the certificate to install"),
      }),
      async execute(args: { host: string; serial: string }, context: any) {
        const g = context.globalArgs;
        const res = await fetch(`${g.caUrl}/v1/bundle/${args.serial}`);
        if (!res.ok) throw new Error(`CA returned ${res.status} for ${args.serial}`);
        const pem = await res.text();
        const path = `${g.certDir}/edge.pem`;
        await Deno.writeTextFile(`${path}.new`, pem);
        await Deno.rename(`${path}.new`, path);

        const reload = await context.runModel({
          definition: g.reloadDefinition,
          method: "execute",
          arguments: { run: "systemctl reload haproxy" },
        });
        if (!reload.ok) {
          context.logger.warning(`reload on ${args.host} reported: ${reload.error.message}`);
        }

        const handle = await context.writeResource("installed", args.host, {
          host: args.host,
          serial: args.serial,
          path,
          installedAt: new Date().toISOString(),
        });
        return { dataHandles: [handle] };
      },
    },
  },
};
EOF

cat > models/@edgeops/cert-issuer/edge-issuer.yaml <<'EOF'
type: '@edgeops/cert-issuer'
typeVersion: 2026.11.30.1
id: 8659ce9a-8131-409d-b38f-f98b6122b22b
name: edge-issuer
version: 1
tags:
  team: edgeops
globalArguments:
  commonName: edge.example.net
  caUrl: 'https://ca.internal.example.net'
  validityDays: 35
  outputDir: /var/lib/edge-certs
methods: {}
EOF

i=0
for id in 8b815da4-f636-478e-abee-9f27d23d37a2 3f0c2a7e-5d51-4b8e-9a7c-2e6f1b9d4c10 a7e4d1b2-9c38-4f6a-8e25-71b0c3d9e5f4; do
  i=$((i + 1))
  cat > "models/@edgeops/edge-cert/edge-lb-$i.yaml" <<EOF
type: '@edgeops/edge-cert'
typeVersion: 2026.11.30.1
id: $id
name: edge-lb-$i
version: 1
tags:
  team: edgeops
globalArguments:
  certDir: /etc/haproxy/certs
  caUrl: 'https://ca.internal.example.net'
  reloadDefinition: haproxy-reload
methods: {}
EOF
done

cat > models/command/shell/haproxy-reload.yaml <<'EOF'
type: command/shell
typeVersion: 2026.02.09.1
id: b982ba1c-c0ee-4679-91c8-e94c0b3e7f10
name: haproxy-reload
version: 1
tags:
  team: edgeops
globalArguments: {}
methods: {}
EOF

cat > workflows/workflow-rotate-edge-certs.yaml <<'EOF'
id: dc0b67fc-a4b1-47bc-bb43-9bf77e9327d0
name: rotate-edge-certs
description: >-
  Monthly rotation of the edge.example.net certificate: archive the current
  certificate, issue a new one from the internal CA, roll it out across the
  HAProxy edge tier one node at a time, then publish it to the CDN.
tags:
  team: edgeops
trigger:
  schedule: "0 3 1 * *"
  timezone: UTC
vaults: [edge-tls]
inputs:
  type: object
  properties:
    dryRun:
      type: boolean
      default: true
      description: Validate the request against the CA without issuing
    edgeNodes:
      type: array
      items:
        type: string
      default: [edge-lb-1, edge-lb-2, edge-lb-3]
    archiveBucket:
      type: string
      default: s3://edgeops-cert-archive
jobs:
  - name: issue
    steps:
      - name: archive-current
        guard: >-
          ${{ data.latest("edge-issuer", "latest") != null &&
          data.latest("edge-issuer", "latest").attributes.serial ==
          data.latest("edge-issuer", "current").attributes.serial }}
        task:
          type: behavior
          behavior: edge-issuer
          methodName: archive
          inputs:
            bucket: ${{ inputs.archiveBucket }}
      - name: issue-cert
        dependsOn:
          - step: archive-current
            condition:
              type: succeeded
        task:
          type: behavior
          behavior: edge-issuer
          methodName: issue
          inputs:
            dryRun: ${{ inputs.dryRun }}
            caToken: ${{ vault.get("edge-tls", "ca-token") }}
  - name: deploy
    dependsOn:
      - job: issue
        condition:
          type: succeeded
    steps:
      - name: install-${{ self.node }}
        forEach:
          item: node
          in: ${{ inputs.edgeNodes }}
        concurrency: 1
        target: ${{ self.node }}
        task:
          type: behavior
          behavior: ${{ self.node }}
          methodName: install
          inputs:
            host: ${{ self.node }}
            serial: ${{ data.latest("edge-issuer", "current").attributes.serial }}
      - name: all-nodes-on-new-serial
        dependsOn:
          - step: install-${{ self.node }}
            condition:
              type: succeeded
        task:
          type: assert
          expr: >-
            inputs.edgeNodes.all(n, data.latest(n, n).attributes.serial ==
            data.latest("edge-issuer", "current").attributes.serial)
          message: Every edge node reports the newly issued serial
          severity: high
  - name: publish
    dependsOn:
      - job: deploy
        condition:
          type: succeeded
    steps:
      - name: push-to-cdn
        task:
          type: workflow
          workflowIdOrName: publish-cdn-cert
version: 1
EOF

cat > workflows/workflow-publish-cdn-cert.yaml <<'EOF'
id: 50036154-22ea-442f-baef-a79fd7a54c13
name: publish-cdn-cert
description: Upload the current edge certificate to the CDN's custom-certificate slot.
tags:
  team: edgeops
vaults: [cdn-api]
jobs:
  - name: upload
    steps:
      - name: upload-bundle
        task:
          type: behavior
          behaviorType: command/shell
          behaviorName: cdn-cert-upload
          methodName: execute
          inputs:
            run: >-
              curl -fsS -X PUT -H "Authorization: Bearer $CDN_TOKEN"
              --data-binary @"$PEM_PATH"
              https://api.cdn.example.net/v2/zones/edge/certificate
            env:
              CDN_TOKEN: ${{ vault.get("cdn-api", "token") }}
              PEM_PATH: ${{ data.latest("edge-issuer", "current").attributes.pemPath }}
version: 1
EOF

cat > workflows/workflow-reissue-edge-cert.yaml <<'EOF'
id: e9277081-bdd0-42e4-af5b-009b8cd9735a
name: reissue-edge-cert
description: >-
  Emergency reissue of the edge certificate from the offline HSM after a key
  compromise. A second engineer reviews the plan at the gate, stores the HSM
  PIN in the edge-tls vault under a key for this run, and passes that key name
  as hsmPinKey when resuming.
tags:
  team: edgeops
autoResume: true
vaults: [edge-tls]
inputs:
  type: object
  properties:
    hsmPinKey:
      type: string
      description: Name of the edge-tls vault key holding the HSM PIN for this run
jobs:
  - name: reissue
    steps:
      - name: show-current
        task:
          type: behavior
          behaviorType: command/shell
          behaviorName: edge-cert-inspect
          methodName: execute
          inputs:
            run: openssl x509 -in "$CERT_PATH" -noout -serial -enddate
            env:
              CERT_PATH: ${{ data.latest("edge-issuer", "current").attributes.pemPath }}
      - name: approve-reissue
        dependsOn:
          - step: show-current
            condition:
              type: succeeded
        task:
          type: manual_approval
          prompt: Reissue edge.example.net from the offline HSM?
      - name: hsm-issue
        dependsOn:
          - step: approve-reissue
            condition:
              type: succeeded
        task:
          type: behavior
          behaviorType: command/shell
          behaviorName: hsm-issue
          methodName: execute
          inputs:
            run: hsm-issue --cn edge.example.net --pin-env HSM_PIN --out /var/lib/edge-certs/
            env:
              HSM_PIN: ${{ vault.get("edge-tls", inputs.hsmPinKey) }}
version: 1
EOF
