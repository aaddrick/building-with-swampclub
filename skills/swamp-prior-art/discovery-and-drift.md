# Shape: Discovery and drift

Snapshot 2026-12-20. Pull counts and scores are from the registry on that date.

**Use when** you must find out what already exists before you manage it, or prove it still matches what you declared: an AWS account nobody inventoried, Terraform state against live resources, a DNS zone, a Pi-hole denylist, UniFi DHCP reservations, a Pi's boot config before a reboot, tool versions across hosts, a tracker that must agree with the forge.

Routing: vendor HTTP API → `api-wrappers.md`; SSH, serial or local shell → `hosts-and-devices.md`; the job is inventory or diff → here. If you need only scored findings, not a desired state, use `audits-and-reports.md`. For AWS, Azure and GCP, check the official `@swamp/aws/*`, `@swamp/azure/*` and `@swamp/gcp/*` types for an observer before writing one (`projects/official.md`).

## The shape

```
observer (read-only, manages nothing)   sweep account / fleet / API → one snapshot resource per run (full list +
                                         complete flag), optionally one resource per object for CEL lookups
    scope first: active regions, one stack, one zone        refuse to classify from a partial listing
declared state                          definition arguments, a manifest, IaC state, or a "baseline" version
drift reader (no API calls of its own)  readModelData / data.latest over the observers → drift resource
                                         missing (declared, not live) · unexpected (live, not declared) · changed
then one of:
    report         workflow-scope report or assert step fails the run
    adopt          candidates → rules decide → (optional LLM advice) → approval gate → bring under management
    converge       plan (default) → apply on request → prune only when asked → re-observe
```

Syntax from `../building-with-swampclub/reference/behaviors.md`, `../building-with-swampclub/reference/workflows.md` and `../building-with-swampclub/reference/data-and-cel.md`. Names are placeholders. The observer is any `api-wrappers` type whose `sync` method also writes one `snapshot` resource per run under one fixed name (a new version each run): `{ complete: boolean, records: [{ name, value }] }`, with `complete: false` when the listing was partial.

Diff the snapshot, not per-object records. `readModelData` returns the latest version of each data name (https://swamp-club.com/manual/reference/extensions/behavior), and nothing retires a name that a later run left out: `data gc` acts only on lifetime and version caps, `data prune` only on deleted definitions. An object deleted remotely keeps its last per-object record as `latest`, so a per-object diff never reports it missing.

```ts
// extensions/behaviors/zone_drift.ts   (reads another behavior's data; makes no API calls)
import { z } from "npm:zod@4";

const Drift = z.object({
  missing: z.array(z.string()).describe("declared but not live"),
  unexpected: z.array(z.string()).describe("live but not declared"),
  changed: z.array(z.string()),
});

export const behavior = {
  type: "@yourcollective/zone-drift",
  version: "2026.12.20.1",
  globalArguments: z.object({
    observer: z.string().describe("Definition name of the read-only observer"),
    declared: z.record(z.string(), z.string()).describe("record name -> expected value"),
  }),
  resources: {
    drift: { description: "Declared vs observed", schema: Drift, lifetime: "infinite" as const, garbageCollection: 100 },
  },
  methods: {
    compare: {
      description: "Diff the observer's latest records against the declared set",
      kind: "read",
      arguments: z.object({}),
      // deno-lint-ignore no-explicit-any
      async execute(_args: Record<string, never>, ctx: any) {
        const [snap] = await ctx.readModelData(ctx.globalArgs.observer, "snapshot");
        if (!snap) throw new Error("observer has no snapshot: run its sync first");
        if (!snap.attributes.complete) throw new Error("latest snapshot is partial: refuse to classify");
        // one snapshot per run, so deleted objects are simply absent from this list
        // deno-lint-ignore no-explicit-any
        const live = new Map(snap.attributes.records.map((r: any) => [r.name, r.value]));
        const want: Record<string, string> = ctx.globalArgs.declared;
        const drift = {
          missing: Object.keys(want).filter((k) => !live.has(k)),
          unexpected: [...live.keys()].filter((k) => !(k in want)) as string[],
          changed: Object.keys(want).filter((k) => live.has(k) && live.get(k) !== want[k]),
        };
        // "latest" is a reserved instance name; use another
        return { dataHandles: [await ctx.writeResource("drift", "current", drift)] };
      },
    },
  },
};
```

```yaml
jobs:
  - name: drift
    steps:
      - name: observe
        task: { type: behavior, behavior: zone-observer, methodName: sync }
      - name: compare
        dependsOn: [{ step: observe, condition: { type: succeeded } }]
        task: { type: behavior, behavior: zone-drift, methodName: compare }
      - name: nothing-undeclared
        dependsOn: [{ step: compare, condition: { type: succeeded } }]
        task:
          type: assert
          expr: >-
            size(data.latest("zone-drift", "current").attributes.unexpected) == 0
          message: "No records outside the declared set"
          severity: high
```

## Variants

- **Observer that manages nothing**: record what is live, never change it. AWS inventory, Config evaluations ("observe, don't manage") and Route53 observation with orphan detection from @webframp ([@webframp/aws/inventory](https://swamp-club.com/extensions/@webframp/aws/inventory), [@webframp/aws/config-compliance](https://swamp-club.com/extensions/@webframp/aws/config-compliance), [@webframp/aws/dns-observation](https://swamp-club.com/extensions/@webframp/aws/dns-observation)).
- **Drift as composition**: a higher-order behavior reads adopt, inventory, Terraform, Config and DNS observations and writes drift state ([@webframp/aws/drift-state](https://swamp-club.com/extensions/@webframp/aws/drift-state)); Terraform state against live AWS as workflow plus report ([@webframp/aws/terraform-drift](https://swamp-club.com/extensions/@webframp/aws/terraform-drift)).
- **Brownfield adoption**: sweep, write candidates, decide, gate, observe. About 40 resource types through Cloud Control with LLM-advised dispositions and approval-gated observe waves ([@webframp/aws/adopt](https://swamp-club.com/extensions/@webframp/aws/adopt)); adopt live AWS and generate Terraform or CDK ([@mellens/swamp-migrate](https://swamp-club.com/extensions/@mellens/swamp-migrate)).
- **IaC state import**: Terraform or OpenTofu state via `show -json` ([@webframp/terraform](https://swamp-club.com/extensions/@webframp/terraform)); Pulumi stack state keyed by URN for CEL ([@ulfamansson/pulumi](https://swamp-club.com/extensions/@ulfamansson/pulumi)).
- **Declared set, then plan, apply, prune**: Pi-hole denylist ([@sntxrr/pihole-denylist](https://swamp-club.com/extensions/@sntxrr/pihole-denylist)); UniFi DHCP reservations with sync, drift, apply ([@sntxrr/unifi-dhcp-reservation](https://swamp-club.com/extensions/@sntxrr/unifi-dhcp-reservation)); a Cloudflare zone that fails on records nobody declared ([@zhann/cloudflare-zone](https://swamp-club.com/extensions/@zhann/cloudflare-zone)).
- **Desired-size pool**: one behavior holds a list instead of one behavior per VM. A libvirt VM pool that publishes per-VM connection facts for downstream SSH behaviors ([@evrardjp/libvirt-vm-pool](https://swamp-club.com/extensions/@evrardjp/libvirt-vm-pool)); kind clusters with reserve, release and reconcile ([@evrardjp/kind-cluster-pool](https://swamp-club.com/extensions/@evrardjp/kind-cluster-pool)).
- **Scope, then sweep**: mark active regions first so per-region inventory skips unused ones ([@dodgy-cloud/aws-region-scan](https://swamp-club.com/extensions/@dodgy-cloud/aws-region-scan)); Resource Explorer first with a fallback, stored in Postgres ([@dodgy-cloud/aws-resource-inventory](https://swamp-club.com/extensions/@dodgy-cloud/aws-resource-inventory)).
- **Factory fan-out across profiles and regions**: IAM discovery across profiles ([@webframp/aws/iam](https://swamp-club.com/extensions/@webframp/aws/iam)); one resource per VPC across profiles and regions ([@jentz/aws-vpc-inventory](https://swamp-club.com/extensions/@jentz/aws-vpc-inventory)).
- **Snapshot before a risky change**: Pi EEPROM, `config.txt` and `cmdline.txt` as versioned data before a reboot ([@aaronge/rpi-boot-config](https://swamp-club.com/extensions/@aaronge/rpi-boot-config)); each host's tool versions against that host's own config ([@jpisgeek/mise](https://swamp-club.com/extensions/@jpisgeek/mise)); AI-tool configs against a manifest ([@maphew/agent-config](https://swamp-club.com/extensions/@maphew/agent-config)).
- **Inventory type beside an action type**: one node resource per machine from the inventory type, a second type acts ([@dataverket/omnictl](https://swamp-club.com/extensions/@dataverket/omnictl)); Hyper-V reads separated from VM actions ([@jpisgeek/hyperv](https://swamp-club.com/extensions/@jpisgeek/hyperv)).
- **Read an existing index instead of walking**: a music catalog from gonic's scan database over SSH without touching the filesystem ([@magistr/music-library](https://swamp-club.com/extensions/@magistr/music-library)); a bounded SSH listing, no recursive `find` ([@magistr/film-library](https://swamp-club.com/extensions/@magistr/film-library)).
- **Reconcile two trackers**: Graphite PR stacks against Linear issue states ([@mgreten/graphite-linear-sync](https://swamp-club.com/extensions/@mgreten/graphite-linear-sync)); a job tracker mirrored with status write-back ([@sntxrr/career-ops](https://swamp-club.com/extensions/@sntxrr/career-ops)); open PRs polled with per-PR watermarks ([@mgreten/github-pr-feed](https://swamp-club.com/extensions/@mgreten/github-pr-feed)).

## Field lessons

- Write observers that manage nothing and record what is live as new versions. Drift then becomes a reader that diffs the latest versions against a baseline. @webframp: the drift detector makes zero AWS API calls of its own (reported). https://webframp.com/posts/drift-detection-as-composition/
- Expect pagination noise in inventory diffs. An S3 drift rate of 69% was a pagination artifact. @webframp. https://webframp.com/posts/drift-detection-as-composition/
- The instance name `latest` is reserved, case-insensitive. Name the drift record something else. @webframp; https://swamp-club.com/manual/reference/data
- Refuse to classify from a partial listing. [@derek/aws/inventory-extras](https://swamp-club.com/extensions/@derek/aws/inventory-extras) fails rather than call snapshots orphaned from an incomplete sweep.
- Make each scan a versioned snapshot, so "new since last run" is a data query. Resources keyed by IP and port ([@jeremy/nmap](https://swamp-club.com/extensions/@jeremy/nmap)); compare only with the last complete scan that used the same settings ([@dodgy-cloud/dnsrecon](https://swamp-club.com/extensions/@dodgy-cloud/dnsrecon)); [@17xande/staticcheck](https://swamp-club.com/extensions/@17xande/staticcheck).
- Let deterministic flags settle what they can, let an LLM advise only on the rest, and give fixed rules the last word. Put an approval gate before anything changes. [@webframp/aws/adopt](https://swamp-club.com/extensions/@webframp/aws/adopt).
- Plan by default, apply on request, prune only when asked. [@sntxrr/pihole-denylist](https://swamp-club.com/extensions/@sntxrr/pihole-denylist). Pruning is the step that deletes things you forgot to declare.
- Fence the account before the sweep. [@jentz/aws-context-guard](https://swamp-club.com/extensions/@jentz/aws-context-guard) checks the profile suffix and caller identity as the first workflow step.
- Snapshot a platform into a machine-readable inventory with an explicit "not observable" list before you migrate it. Store config variable names, never values. shrugpw.com: https://shrugpw.com/work/dont-document-it-snapshot-it/
- Do not hide a broken data contract with `allowFailure: true`. In real PRs, discovery output names did not match workflow inputs and parameters arrived as the literal `"${{ aws_region }}"`; `allowFailure` hid both. @webframp: https://gist.github.com/webframp/dd9b7f899dd325d5708d398b8f1e90fc
- Swamp can reverse-engineer an existing system (ServiceNow) so it can be orchestrated deterministically. Enterprise media case study: https://swamp-club.com/case-studies/enterprise-media-onboarding
- Record prior migrations' failures as data; what lives in heads evaporates. Watson Labs (@swamp_lord): https://blog.watson-labs.co.uk/vendor-lock-in/
- Describe many like objects in one desired-state list on a pool behavior, not one behavior per object. @evrardjp: https://www.tlaas.eu/blog/lab-infrastructure-with-swamp/

## Flagships

**@webframp/aws/adopt** (900 pulls). Brownfield adoption of AWS resources, whatever created them. `plan_account_sweep` enumerates about 40 resource types in a region through Cloud Control and writes adoption candidates with deterministic flags, live dependencies, swamp-managed matching and coverage gaps. `prepare_judgement` and `decide` turn the plan into dispositions: flags settle what they can, a decision model (`@swamp/typesafe-ai` through `@webframp/typesafe-batch`) advises on the rest, fixed rules have the last word, and the result is ordered into observe waves. The `adopt-find-unmanaged` workflow runs it through an approval gate to read-only observation. Read it for the full sweep, judge, gate pipeline. [registry](https://swamp-club.com/extensions/@webframp/aws/adopt) · [source](https://github.com/webframp/swamp-extensions)

**@webframp/aws/drift-state** with **@webframp/aws/terraform-drift** (67 and 83 pulls). Drift as composition: observers (adopt, inventory, Terraform state, Config, DNS) record versions, and drift-state reads them without calling AWS itself. The write-up explains the design, the pagination artifact that produced a false 69% drift rate, and the reserved `latest` name. Read it before you write any drift detector. [registry](https://swamp-club.com/extensions/@webframp/aws/drift-state) · [source](https://github.com/webframp/swamp-extensions) · [write-up](https://webframp.com/posts/drift-detection-as-composition/)

**@sntxrr/pihole-denylist** (61 pulls). A small, complete converge loop: declare the denylist, plan by default, apply on request, prune only when asked. Read it as the minimal template for a declared-state behavior over a homelab or SaaS API. [registry](https://swamp-club.com/extensions/@sntxrr/pihole-denylist) · [source](https://github.com/sntxrr/swamp-pihole-denylist)

Full list: `projects/discovery-and-drift.md`.

Related shapes: `api-wrappers.md` (the observers), `hosts-and-devices.md` (host and device inventory), `extending-types.md` (adding drift to someone else's type). Data queries and CEL: `../building-with-swampclub/reference/data-and-cel.md`.
