# Shape: Extending types

Snapshot 2026-12-20. Pull counts and scores are from the registry on that date.

**Use when** an existing type already models your system but lacks something: an official `@swamp/*` type with no power or `ensure` method, another author's type with no drift check, a base type whose schema drops a field, several of your types that should share one cache or one record contract, or a coordinator that should run other behaviors instead of re-implementing them.

## The shape

```
need a capability
  → swamp extension search / swamp behavior type describe <type> --json     does a type already cover the domain?
  → yes, method missing         graft: export const extension = { type, resources?, methods }
                                reuse the base type's globalArguments and resource names; add your own spec
  → yes, but it must differ     drop-in replacement with identical inputs and outputs, or a vendored fork
                                (record provenance; fork only when upstream cannot do it)
  → several types, one concern  shared primitive: a cache, transport, canonical record or ledger that others READ
  → orchestration               compose through data (data.latest) first; context.runModel only to run and branch
manifest: list the target's extension under dependencies so a pull installs it
```

The sketch is trimmed from a real graft, [@puddleworks/hetzner-cloud-power](https://github.com/mesgme/hetzner-cloud-power), which adds power actions to the official `@swamp/hetzner-cloud/servers` type. Helpers (`stateInstanceName`, `runPowerAction`) are elided.

```ts
// extensions/models/hetzner_cloud_power.ts   (trimmed from mesgme/hetzner-cloud-power)
import { z } from "npm:zod@4";

const PowerRecordSchema = z.object({
  serverName: z.string(),
  serverId: z.number().int(),
  action: z.enum(["poweron", "poweroff", "shutdown"]),
  previousStatus: z.string(),
  status: z.string(),
  reachedTarget: z.boolean(),
  recordedAt: z.iso.datetime(),
});

function powerMethod(
  action: "poweron" | "poweroff" | "shutdown", description: string,
  defaults: { maxPollAttempts: number; pollIntervalMs: number },
) {
  return {
    description,
    arguments: z.object({
      maxPollAttempts: z.number().int().min(1).max(200).default(defaults.maxPollAttempts),
      pollIntervalMs: z.number().int().min(0).max(60_000).default(defaults.pollIntervalMs),
    }),
    // deno-lint-ignore no-explicit-any
    execute: async (args: { maxPollAttempts: number; pollIntervalMs: number }, ctx: any) => {
      // runPowerAction (elided): ctx.readResource() the base type's `state` written by its lookup,
      // refuse a no-op, POST the action, poll until the target status or maxPollAttempts
      const { server, record } = await runPowerAction(action, args, ctx);
      const stateHandle = await ctx.writeResource("state", stateInstanceName(record.serverName), server);
      const powerHandle = await ctx.writeResource("power", `${stateInstanceName(record.serverName)}-power`, record);
      if (!record.reachedTarget) throw new Error(`${action} did not reach its target status`);
      return { dataHandles: [stateHandle, powerHandle] };
    },
  };
}

export const extension = {
  type: "@swamp/hetzner-cloud/servers",                // the type you do not own
  resources: {
    power: {
      description: "Last power action on the server",
      schema: PowerRecordSchema,
      lifetime: "infinite" as const,
      garbageCollection: 20,
    },
  },
  // The registry records no methods for this extension. Static catalogs read literals, so a factory
  // call likely hides them from the Extends list (inferred). Prefer inline method object literals.
  methods: [
    {
      poweron: powerMethod("poweron", "Power on the server and wait until it is running.", { maxPollAttempts: 10, pollIntervalMs: 1500 }),
      poweroff: powerMethod("poweroff", "Hard power-off and wait until it is off.", { maxPollAttempts: 10, pollIntervalMs: 1500 }),
      shutdown: powerMethod("shutdown", "Graceful ACPI shutdown; fails if still running after polling.", { maxPollAttempts: 40, pollIntervalMs: 3000 }),
    },
  ],
};
```

```yaml
# manifest.yaml (from the same repo)
name: "@puddleworks/hetzner-cloud-power"
models:
  - hetzner_cloud_power.ts
dependencies:
  - "@swamp/hetzner-cloud"
```

Use it on an existing definition of the base type. Run `lookup` once so the base `state` exists, then `swamp behavior run my-server poweron`; without it the method throws "No state for server ... Run `lookup` (or `adopt`) on this model first". Published grafts write `methods` as an array of maps; the manual calls it a methods map (https://swamp-club.com/manual/reference/extensions/lifecycles).

## Variants

- **Graft a method onto an official type**: `ensure` for Cloudflare DNS records that finds by a swamp-name comment, creates, or patches drift ([@zhann/cloudflare-dns-record](https://swamp-club.com/extensions/@zhann/cloudflare-dns-record)); `deploy_assets` and `ensure_routing` on Workers ([@zhann/cloudflare-workers](https://swamp-club.com/extensions/@zhann/cloudflare-workers)); a dry-run-default find-or-create on Turnstile ([@goodcraft/turnstile](https://swamp-club.com/extensions/@goodcraft/turnstile)); a fan-out `discover` on EC2/ECS/ELBv2 ([@aaronge/aws-disco](https://swamp-club.com/extensions/@aaronge/aws-disco)); EC2 cutover methods that refuse unexpected state and are no-ops when done ([@derek/aws-ec2-cutover](https://swamp-club.com/extensions/@derek/aws-ec2-cutover)).
- **Graft onto another community author's type**: an idempotent `fork_project` that the base GraphQL path cannot do ([@kneel/gitlab-fork](https://swamp-club.com/extensions/@kneel/gitlab-fork)); code-reading methods on a metadata-only Forgejo type ([@jamesakeech/forgejo-code](https://swamp-club.com/extensions/@jamesakeech/forgejo-code)); service-account admin and LogQL on @keeb/grafana ([@shrug/grafana-ext](https://swamp-club.com/extensions/@shrug/grafana-ext)); `ensure` and `teardown` on a docker-compose type ([@dataverket/docker-compose](https://swamp-club.com/extensions/@dataverket/docker-compose)).
- **Drift or a fix layered on someone else's type**: drift detection and change proposals on @john/tailscale-acl ([@sntxrr/tailscale-acl-drift](https://swamp-club.com/extensions/@sntxrr/tailscale-acl-drift)); setting a field the base schema silently strips, then asserting the read-back ([@sntxrr/tailscale-external-acl-management](https://swamp-club.com/extensions/@sntxrr/tailscale-external-acl-management)); community add-ons gathered onto official `@swamp/tailscale` types ([@bixu/tailscale-community](https://swamp-club.com/extensions/@bixu/tailscale-community)).
- **Batch method on a shared type**: `triage_batch` on `@swamp/typesafe-ai` evaluates many items while holding the behavior lock once ([@webframp/typesafe-batch](https://swamp-club.com/extensions/@webframp/typesafe-batch)).
- **Attach a lifecycle to a type you do not own**: `export const extension` with `lifecycle` and an optional `select` on name or tags. See `../building-with-swampclub/reference/lifecycles.md`.
- **Drop-in replacement**: the `run` method of `@swamp/agent-runner` with identical inputs and outputs, on the Agent SDK ([@vcjdeboer/agent-sdk-runner](https://swamp-club.com/extensions/@vcjdeboer/agent-sdk-runner)); a superset type that does everything the S3 device type does plus display methods ([@vcjdeboer/s3-panel](https://swamp-club.com/extensions/@vcjdeboer/s3-panel)).
- **Vendored fork when upstream cannot**: `@swamp/container-image`'s `run` is a foreground `docker run --rm`, so a fork adds run/keep-alive for long-lived services ([@svendowideit/container-service](https://swamp-club.com/extensions/@svendowideit/container-service)). Forks that record their provenance: [@dataverket/github](https://swamp-club.com/extensions/@dataverket/github), [@jamesakeech/mongodb-datastore](https://swamp-club.com/extensions/@jamesakeech/mongodb-datastore).
- **Shared cache or transport that other types read**: a disk-backed HTTP cache with fetch-free Wikipedia and Wikidata clients that read it ([@svendowideit/web-cache](https://swamp-club.com/extensions/@svendowideit/web-cache)).
- **Canonical record contract across sources**: a CSV/OFX parser and a Mercury bank reader emit the same transaction record ([@shrug/bank-import](https://swamp-club.com/extensions/@shrug/bank-import), [@shrug/mercury](https://swamp-club.com/extensions/@shrug/mercury)); a neutral inventory record other domains extend ([@stateless/inventory](https://swamp-club.com/extensions/@stateless/inventory)).
- **Data-only types and ledgers**: a type that only tracks compose project structure, paired with an executor type ([@shelson/compose-project](https://swamp-club.com/extensions/@shelson/compose-project)); a processed-id ledger so reruns skip done work ([@tagur/processed-tracker](https://swamp-club.com/extensions/@tagur/processed-tracker)); a sourced, versioned knowledge base with provenance on every entry ([@stateless/sourced-kb](https://swamp-club.com/extensions/@stateless/sourced-kb)).
- **Site-specific wrapper over a generic type**: a workflow drives a generic swamp-worker type with `@swamp/ssh` ([@figy/swamp-worker](https://swamp-club.com/extensions/@figy/swamp-worker)); nine workflows compose ko, cosign, flux and crane types into signed pipelines ([@dataverket/signed-images](https://swamp-club.com/extensions/@dataverket/signed-images)).
- **New execution driver**: method commands run inside aurae cells through the `drivers` content type ([@mccormick/aurae](https://swamp-club.com/extensions/@mccormick/aurae)).

## Field lessons

- Add a method to an existing type before you fork or rewrap it. Fork only when upstream cannot do the job. Seen across @puddleworks/hetzner-cloud-power, @zhann/*, @shrug/grafana-ext, @sntxrr/tailscale-acl-drift; forks include @svendowideit/container-service, @mgreten/software-factory, @dataverket/github, @jamesakeech/mongodb-datastore, @bad-at-naming/libvirt and @shrug/grafana.
- Describe the target type first: `swamp behavior type describe <type> --json`. A graft must reuse its global arguments and instance naming. Generated CLAUDE.md rule 2 (written in the legacy `swamp model type describe` spelling): https://github.com/jhuntwork/swamp-extensions
- Give your own output its own spec and its own instance name. The Hetzner graft writes `power` under `<name>-power` because Swamp rejects a run whose handles share an instance name (source comment, https://github.com/mesgme/hetzner-cloud-power).
- List the target's extension under `dependencies` in the manifest so a pull installs it. A missing target fails with "Install the extension that provides it". https://swamp-club.com/manual/how-to/extensions/invoke-behaviors-from-behaviors
- A pull warns `Extension grafts methods onto types it does not define`, and the registry lists grafts under **Extends**. Say in the README which type you extend and why. https://swamp-club.com/manual/reference/extensions/management
- A base type's schema can drop fields silently. Assert the read-back value after writing through someone else's type. [@sntxrr/tailscale-external-acl-management](https://swamp-club.com/extensions/@sntxrr/tailscale-external-acl-management).
- Fork a shared extension only to strip an unrelated concern (SSH bundled into libvirt), publish the fork, and merge it back into a shared collective. @evrardjp with @magistr ([@bad-at-naming/libvirt](https://swamp-club.com/extensions/@bad-at-naming/libvirt)). https://www.tlaas.eu/blog/my-experience-with-swamp-extensions/
- Cross-collective collaboration still has friction (who hosts, who merges); the private fork is always faster. Decide that cost up front. @evrardjp, same source.
- Expect a later `@swamp/*` type to overlap a community one; neither is a superset. Check the official one first (`projects/official.md`). @webframp calls the overlap a health signal for his own extension, 38 days apart (reported). https://webframp.com/posts/extension-overlap-is-a-health-signal/. Expect parallel extensions for one product (@shrug/grafana forks @keeb/grafana and coexists with @shrug/grafana-admin).
- Compose through data by default. Use `context.runModel()` only when one method must run another behavior and branch on the result. It returns `{ ok: false }` instead of throwing, is unavailable on remote workers, stops at depth 10 or 100 calls, and if two behaviors call each other both wait until one fails at the lock timeout (`SWAMP_LOCK_TIMEOUT_MS`, default 60 seconds) with `{ ok: false }`. The target sees only its own extension's vault bindings. See `../building-with-swampclub/reference/behaviors.md`.
- In-process `context.runModel()` replaced shell-outs to `swamp` across one author's extensions, with a shell fallback for older clients. @mgreten: https://matgreten.dev/posts/swamp-fables/
- Hold a shared type's lock once per batch, not once per item, and never store raw item text. [@webframp/typesafe-batch](https://swamp-club.com/extensions/@webframp/typesafe-batch) fingerprints the input with SHA-256 and writes one failure record per item.
- When another author's workflow expects different frontmatter or inputs, adapting it can cost more than writing your own: one was rebuilt "in a few hours" (one report). https://blog.fi.gy/telling-swamp-what-i-want

## Flagships

**@puddleworks/hetzner-cloud-power** (8 pulls). The cleanest small graft in the registry. It adds `poweron`, `poweroff` and `shutdown` to the official `@swamp/hetzner-cloud/servers` type (from `@swamp/hetzner-cloud`, 34,502 pulls for the whole extension), resolves the token the same way the official type does, refuses a no-op before calling the API, polls to the target status, refreshes the official `state` resource and writes its own `power` record. Pure helpers are exported for a sibling test file. Read it first when you need a method an official type lacks. [registry](https://swamp-club.com/extensions/@puddleworks/hetzner-cloud-power) · [source](https://github.com/mesgme/hetzner-cloud-power)

**@webframp/typesafe-batch** (36,652 pulls; a count this high likely includes automated pulls). Adds one method, `triage_batch`, to `@swamp/typesafe-ai`: many compact `{id, state}` items against one shared set of typed questions while holding the behavior lock once. It writes one resource with each item's answers, a SHA-256 fingerprint of the input, aggregate token usage, and a failure record per item; raw item state and question text are never stored. Read it for a graft that changes the cost profile of a shared type. [registry](https://swamp-club.com/extensions/@webframp/typesafe-batch) · [source](https://github.com/webframp/swamp-extensions)

**@svendowideit/web-cache** with **@svendowideit/wikipedia** and **@svendowideit/wikidata** (82, 60 and 58 pulls). One disk-backed HTTP cache that other types read instead of fetching; the Wikipedia and Wikidata clients are fetch-free and build request plans against it. Read it for the shared-primitive pattern: one type owns the network, domain types own the meaning. [registry](https://swamp-club.com/extensions/@svendowideit/web-cache) · [source](https://github.com/svendowideit/swamp-extensions)

Full list: `projects/extending-types.md`.

Related shapes: `api-wrappers.md` (when no type covers the domain yet), `discovery-and-drift.md` (drift added to existing types), `vault-and-datastore-providers.md` (extending Swamp itself rather than a type). Grafts and lifecycle attachment: `../building-with-swampclub/reference/behaviors.md`, `../building-with-swampclub/reference/lifecycles.md`.
