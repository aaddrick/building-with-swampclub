# Shape: API wrappers

Snapshot 2026-12-20. Pull counts and scores are from the registry on that date.

**Use when** an agent or workflow must work with an external system through its API or CLI, repeatably and with history: a cloud account, a Git forge, a DNS provider, a SaaS admin API, a self-hosted app, an `az`/`gh`/`openstack` CLI, a game store, a bank feed, an MCP server.

This is the default shape. Routing: vendor HTTP API or CLI → here; SSH, serial or local shell → `hosts-and-devices.md`; the job is inventory or diff → `discovery-and-drift.md`.

## The shape

```
swamp extension search <vendor>
  → official @swamp/<vendor>/* exists? use it, or graft a method (prior-art/extending-types.md)
  → community package exists? pull it → else write a type
definition: globalArguments (endpoint, token = ${{ vault.get(...) }})
  → pre-flight check (credentials, scope)           runs before every mutating method
  → sync / list / get (kind: list|read)             one resource per remote object (+ optional rollup)
  → ensure / create / update                        dryRun default → read LIVE remote state → skip if equal
                                                      → write → read back → record the result
  → delete                                          idempotent: "already gone" is success, still writes a record
  → downstream: data.latest(...) in other definitions, workflow steps, reports
```

One type per remote resource kind. Logic in the type, configuration in YAML, secrets in a vault. Syntax below follows `../building-with-swampclub/reference/behaviors.md`; the API, paths and names are placeholders.

```ts
// extensions/behaviors/widget.ts   (placeholder API: replace endpoint paths and schema)
import { z } from "npm:zod@4";

const Widget = z.object({ id: z.string(), name: z.string(), size: z.number() });

// deno-lint-ignore no-explicit-any
async function api(ctx: any, path: string, init: RequestInit = {}) {
  const res = await fetch(`${ctx.globalArgs.endpoint}${path}`, {
    ...init,
    headers: { Authorization: `Bearer ${ctx.globalArgs.token}`, "Content-Type": "application/json" },
    signal: ctx.signal,
  });
  if (res.status === 404) return null;
  if (!res.ok) throw new Error(`${init.method ?? "GET"} ${path} -> ${res.status}`);
  return await res.json();
}

export const behavior = {
  type: "@yourcollective/widget",
  version: "2026.12.20.1",
  globalArguments: z.object({
    endpoint: z.string().url().describe("API base URL"),
    token: z.string().meta({ sensitive: true }).describe("API token, from a vault"),
  }),
  resources: {
    widget: { description: "One remote widget", schema: Widget, lifetime: "infinite" as const, garbageCollection: 20 },
  },
  methods: {
    sync: {
      description: "Write one resource per remote widget",
      kind: "list",
      arguments: z.object({}),
      // deno-lint-ignore no-explicit-any
      async execute(_args: Record<string, never>, ctx: any) {
        const items = Widget.array().parse(await api(ctx, "/widgets"));
        const dataHandles = [];
        for (const w of items) dataHandles.push(await ctx.writeResource("widget", w.name, w));
        // A widget deleted remotely keeps its last record as "latest": nothing retires it.
        // To detect deletions, see the snapshot sketch in prior-art/discovery-and-drift.md.
        return { dataHandles };
      },
    },
    ensure: {
      description: "Make a widget match the arguments. Dry run unless dryRun=false",
      arguments: z.object({ name: z.string(), size: z.number(), dryRun: z.boolean().default(true) }),
      // deno-lint-ignore no-explicit-any
      async execute(args: { name: string; size: number; dryRun: boolean }, ctx: any) {
        const live = await api(ctx, `/widgets/${args.name}`);  // the remote, never ctx.readResource
        if (live && live.size === args.size)                      // converged: record live state, no remote write
          return { dataHandles: [await ctx.writeResource("widget", args.name, Widget.parse(live))] };
        if (args.dryRun) { ctx.logger.info("Would set {name} to {size}", args); return {}; }
        await api(ctx, `/widgets/${args.name}`, { method: "PUT", body: JSON.stringify({ size: args.size }) });
        const after = Widget.parse(await api(ctx, `/widgets/${args.name}`)); // read back
        if (after.size !== args.size) throw new Error(`write to ${args.name} did not stick`);
        return { dataHandles: [await ctx.writeResource("widget", after.name, after)] };
      },
    },
  },
};
```

```yaml
# definition: swamp behavior create @yourcollective/widget prod-widgets --global-arg ...
globalArguments:
  endpoint: https://api.example.com/v1
  token: ${{ vault.get('prod', 'WIDGET_TOKEN') }}
```

Run it: `swamp behavior run prod-widgets sync`, then `swamp behavior run prod-widgets ensure --input name=web --input size=3` (dry run) and again with `--input dryRun=false`.

## Variants

- **One type per resource kind**: nine Zitadel types each with full CRUD ([@dataverket/zitadel](https://swamp-club.com/extensions/@dataverket/zitadel)); one New Relic type per entity kind ([@shelson/newrelic](https://swamp-club.com/extensions/@shelson/newrelic)); FreeIPA user/host/group/dns/policy as five extensions ([@shrug/freeipa/user](https://swamp-club.com/extensions/@shrug/freeipa/user)).
- **Per-service family under one author**: one extension per sub-API, published from one monorepo. @webframp ships Cloudflare (27), Snyk (20), Griptape (15), Datadog (14), DNSimple (11), fal.ai (9); @sntxrr ships 28 Scaleway products; @keeb ships 29 generated Twilio sub-APIs and 8 Ashby ones behind an umbrella. Consumers pull only what they use.
- **CLI wrapper**: shell out to a vendor CLI and type its JSON. 44 Azure types over `az` ([@dougschaefer/azure](https://swamp-club.com/extensions/@dougschaefer/azure); check the 301 official `@swamp/azure/*` extensions first), GitHub over `gh` ([@webframp/github](https://swamp-club.com/extensions/@webframp/github)), 16 OpenStack types ([@dataverket/openstack](https://swamp-club.com/extensions/@dataverket/openstack)), the Cloudflare `cf` CLI with writes dry-run by default ([@sntxrr/cloudflare-cf](https://swamp-club.com/extensions/@sntxrr/cloudflare-cf)).
- **Native protocol client, no shell-out**: Koji XML-RPC with Kerberos from a sibling type ([@kneel/koji](https://swamp-club.com/extensions/@kneel/koji)), ManageSieve on Deno TCP/TLS ([@shrug/managesieve](https://swamp-club.com/extensions/@shrug/managesieve)), App Store Connect ES256 JWT signed in WebCrypto ([@dougschaefer/app-store-connect](https://swamp-club.com/extensions/@dougschaefer/app-store-connect)).
- **Read-only package beside the write package**: [@keeb/mailgun-readonly](https://swamp-club.com/extensions/@keeb/mailgun-readonly) (GET only), [@mgreten/gmail-read](https://swamp-club.com/extensions/@mgreten/gmail-read) and [@mgreten/datadog-readonly](https://swamp-club.com/extensions/@mgreten/datadog-readonly) ("no write methods by design"), [@bmonty/tastytrade-readonly](https://swamp-club.com/extensions/@bmonty/tastytrade-readonly) (endpoint allowlist; refuses a token that can trade).
- **Declared state, plan then apply**: the definition declares the desired set; `plan` shows the diff, `apply` converges. RabbitMQ vhosts and queues ([@dodgy-cloud/rabbitmq](https://swamp-club.com/extensions/@dodgy-cloud/rabbitmq)), Pi-hole A-records ([@magistr/pihole](https://swamp-club.com/extensions/@magistr/pihole)), AdGuard rewrites ([@lint/adguard](https://swamp-club.com/extensions/@lint/adguard)). See `discovery-and-drift.md`.
- **Guarded writes**: dry-run-first with savepoint rollback on a firewall ([@dougschaefer/opnsense-firewall](https://swamp-club.com/extensions/@dougschaefer/opnsense-firewall)); deletes behind a confirmation gate ([@craftquest/mux](https://swamp-club.com/extensions/@craftquest/mux)); an irreversible retention lock as its own confirmed step ([@dodgy-cloud/oci-object-storage](https://swamp-club.com/extensions/@dodgy-cloud/oci-object-storage)); preflight, plan, apply, read-back verify ([@jeremy/github-pr](https://swamp-club.com/extensions/@jeremy/github-pr)).
- **Secret minted straight into a vault**: new IAM access key delivered into a vault item and verified ([@sntxrr/aws-access-key](https://swamp-club.com/extensions/@sntxrr/aws-access-key)); Stripe webhook secrets returned vaulted ([@goodcraft/stripe](https://swamp-club.com/extensions/@goodcraft/stripe)); a domain authCode never stored as data ([@dougschaefer/godaddy](https://swamp-club.com/extensions/@dougschaefer/godaddy)).
- **MCP server as typed methods**: all three tools of a hotel-search MCP server ([@keeb/hotelist](https://swamp-club.com/extensions/@keeb/hotelist)); Glean search with OAuth refresh and allowlist-gated writes ([@adamchubbuck/glean](https://swamp-club.com/extensions/@adamchubbuck/glean)).
- **One shared client or transport, many types**: nine Microsoft Graph types over one app-only client ([@dougschaefer/ms-graph](https://swamp-club.com/extensions/@dougschaefer/ms-graph)); one authenticated Garmin transport whose cache domain types read ([@svendowideit/garmin](https://swamp-club.com/extensions/@svendowideit/garmin)); a generic Grist type used as a foundation ([@mgreten/grist](https://swamp-club.com/extensions/@mgreten/grist)).
- **Fallback where the API is missing**: a companion admin shim for a tool with no admin API ([@kitquiet/shelfarr](https://swamp-club.com/extensions/@kitquiet/shelfarr)); Security & Compliance PowerShell where REST lacks eDiscovery admin ([@dougschaefer/purview](https://swamp-club.com/extensions/@dougschaefer/purview)); GraphQL with REST fallback ([@webframp/gitlab](https://swamp-club.com/extensions/@webframp/gitlab)).

## Field lessons

- Reconcile `ensure` and `create_or_update` against the remote, not Swamp data. After a delete, `readResource` still returns the prior data with a tombstone flag, so a local-only check PATCHed a resource that no longer existed. @mfbaig35r: bug shipped in v0.8, fixed in v0.11 (reported). https://canonical.agency/essays/what-four-hours-of-human-ai-engineering-actually-ships
- Read back after every write. A base type's zod schema stripped a field, sent an empty PATCH and reported success ([@sntxrr/tailscale-external-acl-management](https://swamp-club.com/extensions/@sntxrr/tailscale-external-acl-management)); a FreeIPA cert method returned success on a no-op (https://thepotato.tech/posts/swamp-as-a-service/). @jeremy/github-pr and @mgreten/linear (fail-closed verified deletion) build the read-back into the method.
- Default writes to dry run; apply only on an explicit argument. Seen across @goodcraft/github, @emberdotlink/github-agent, @dmc/forgejo, @dougschaefer/webflow, @sntxrr/cloudflare-cf, @shrug/listmonk (sends hard-gated).
- Make `ensure` skip identical state. Native APIs often cannot express an upsert: Technitium's add fails on existing records and update fails on absent ones ([@jamesakeech/technitium](https://swamp-club.com/extensions/@jamesakeech/technitium), written "after rebuilding a live authoritative pair"); a GitLab fork returns 409 when the fork exists ([@kneel/gitlab-fork](https://swamp-club.com/extensions/@kneel/gitlab-fork)); Vercel DNS upsert skips identical records ([@goodcraft/vercel](https://swamp-club.com/extensions/@goodcraft/vercel)).
- Resolve credentials from a vault at run time. Do not fall back to the ambient SDK chain ([@g2rant/aws-cloudwatch-metrics](https://swamp-club.com/extensions/@g2rant/aws-cloudwatch-metrics)) and never store values as data (@craftquest/laravel-cloud env values, @dougschaefer/godaddy authCode). Mark token fields `.meta({ sensitive: true })`; see `../building-with-swampclub/reference/vaults.md`.
- Give a vendor API that rejects query-parameter keys a header auth path, and keep the token in a vault. thepotato.tech (@kneel): "the legacy ?Bugzilla_api_key= query param ... gets you an HTTP 400". https://thepotato.tech/posts/what-does-fedora-want-from-me-today/
- Write one resource per remote object, plus a rollup if a report needs one. Per-object resources are CEL-queryable: @keeb/truenas and @keeb/mikrotik-routeros ("decomposed per-object typed resources"), @tagur/netbox, @webframp/github (one resource per code-scanning alert).
- Land raw JSON first and type it later, so upstream schema drift does not break ingest. @mfbaig35r. https://canonical.agency/essays/what-four-hours-of-human-ai-engineering-actually-ships
- Bound the API: back off on 429 ([@magistr/kaiten](https://swamp-club.com/extensions/@magistr/kaiten)), retry 429/5xx only for idempotent calls ([@dougschaefer/servicenow](https://swamp-club.com/extensions/@dougschaefer/servicenow)), cap pagination ([@jamesakeech/gitlab-work-items](https://swamp-club.com/extensions/@jamesakeech/gitlab-work-items)), and design for pay-per-read billing ([@dougschaefer/x-posts](https://swamp-club.com/extensions/@dougschaefer/x-posts)).
- Type-check and registry score are not validation. Only a real API call caught a serverless restriction. @mfbaig35r: 15 behaviors, v0.1 to v0.13 in about four hours, each smoke-tested against a real workspace (reported). https://canonical.agency/essays/what-four-hours-of-human-ai-engineering-actually-ships
- Write registry-visible zod fields on one line with a string-literal `.describe("...")`, or the registry page drops them. @reset: 38 of 258 arguments listed before the fix (reported). https://reset.dev/blog/what-the-swamp-registry-reads/
- Do not wrap the same CLI in several `command/shell` definitions; that is the signal to search the registry or write a typed behavior. https://swamp-club.com/manual/explanation/behaviors-types-and-methods#the-built-in-commandshell-type
- When an existing type covers the domain but lacks a method, add the method instead of going around it with curl or shell. Swamp's generated agent rules (rule 2), as seen in https://github.com/keeb/swamp-ssh and https://github.com/jhuntwork/swamp-extensions; rule 1 says to prefer official `@swamp/*` extensions first. See `extending-types.md`.
- Start a CLI child process with `clearEnv: true` and pass only `PATH`, `HOME` and the secret it needs; otherwise it inherits `SWAMP_API_KEY`. https://swamp-club.com/manual/reference/vaults#passing-a-secret-to-a-child-process
- Upstream APIs disappear. The public Jikan API shut down on 2026-10-01 and [@keeb/mal](https://swamp-club.com/extensions/@keeb/mal) moved to a compatible provider. Keep the provider URL a global argument.
- Build one corpus of behaviors per technology so each new job starts from existing blocks. @dougschaefer, American Sound: "100s" of integrations (reported). https://swamp-club.com/case-studies/american-sound-integrations

## Flagships

**@mfbaig35r/databricks** (41 pulls). Databricks jobs, pipelines, warehouses and Unity Catalog as 15 behaviors with `create_or_update` reconciled against the live workspace. The author's write-up shows the build at agent speed (v0.1 to v0.13 in about four hours, reported), the tombstone bug that local-state idempotency caused, and the fix. Read it for the "reconcile against the remote" rule and for release-by-release smoke testing. [registry](https://swamp-club.com/extensions/@mfbaig35r/databricks) · [source](https://github.com/mfbaig35r/swamp-databricks) · [write-up](https://canonical.agency/essays/what-four-hours-of-human-ai-engineering-actually-ships). The same author ships [@mfbaig35r/snowflake](https://swamp-club.com/extensions/@mfbaig35r/snowflake).

**@dougschaefer/ms-graph** (2,295 pulls). Nine Microsoft Graph types over one shared app-only client: calendar, places, users, groups, mail, teams, presence, SharePoint and Intune. Delta-query sync for users, groups and calendarView; token caching and automatic paging; Intune device actions are confirmation-gated; app credentials come from a vault. It supersedes two narrower extensions by the same author. Read it for the shared-client layout and for how one broad wrapper replaces several small ones. It comes from the American Sound per-technology corpus. [registry](https://swamp-club.com/extensions/@dougschaefer/ms-graph) · [source](https://github.com/dougschaefer6/swamp-ms-graph) · [case study](https://swamp-club.com/case-studies/american-sound-integrations)

**@webframp/cloudflare and family** (1,931 pulls for the umbrella; 45 to 554 for the 26 sub-API extensions). Zones, DNS, WAF, Workers and cache in the umbrella, then one extension per Cloudflare product (Access, Tunnel, Workers scripts, R2, D1, Queues and more). It lives in a large monorepo with tests and license rules in its CLAUDE.md, beside the same layout for Snyk, Datadog and DNSimple. Read it for how to split a large vendor API so consumers pull only the part they use. To use Cloudflare, prefer the official `@swamp/cloudflare/*` (94 extensions, including access, tunnel, dns, queues, pages and workers); see `projects/official.md`. [registry](https://swamp-club.com/extensions/@webframp/cloudflare) · [source](https://github.com/webframp/swamp-extensions)

Curated list: `projects/api-wrappers.md` (358 of the 492 community extensions of this shape, one bullet per API; find the rest with `swamp extension search <api>`). Use it to answer "is there prior art for vendor X?", not as a design reference; the flagships carry the design. Official families: `projects/official.md`.

Related shapes: `extending-types.md` (add a method instead of a new wrapper), `discovery-and-drift.md` (sweep and converge), `hosts-and-devices.md` (when the transport is SSH or serial, not HTTP), `vault-and-datastore-providers.md` (where the tokens live).
