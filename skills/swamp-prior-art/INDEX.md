# Prior Art Index

What the community built on Swamp, grouped by **implementation shape**, not by industry. A Proxmox VM, a Steam release and a DNS record share a shape when they are built the same way, so they share one sketch and one set of field lessons.

Snapshot 2026-12-20. Sources: the 1,413 community extensions in the [registry](https://swamp-club.com/extensions), of which 1,279 are listed (the API-wrappers list is curated; thin and near-duplicate wrappers are left out) (the 1,049 official `@swamp/...` extensions are listed by family in `projects/official.md`; check them before any community project), Swamp Club's [case studies](https://swamp-club.com/case-studies), [CVE response pages](https://swamp-club.com/cve) and [community spotlight](https://swamp-club.com/community-spotlight), authors' blogs and repos, and 100 public GitHub repos that never reached the registry. Most projects are a few weeks or months old and built by one person. Treat them as design references, not proven production systems. Numbers are author-reported unless a line says otherwise. Pull counts are from the registry on the snapshot date. Pulls include automatic dependency and auto-resolve fetches, so they measure use by other repos, CI and serve, not merit.

## How to use

1. Check `projects/official.md`. If an official type covers the system, use or extend it (`extending-types.md`).
2. Find your intent in the table. Open only that shape file.
3. Or grep: `grep -ril "<keyword>" <skill root>/`. Try a product (proxmox, gitlab, steam, tailscale), a technique (dry-run, fencing, outbox, okExitCodes, plan_id), or an author namespace (@webframp, @mgreten, @keeb).
4. Each shape file holds the shape, a sketch, variants, field lessons and two or three flagships. The list for each shape, grouped by sub-type (by API for wrappers), is in `projects/<shape>.md` (for example `projects/gates-and-approvals.md`). The grep in step 3 searches those lists too. Fetch an extension's source only when you need its details: `swamp extension pull <name>` or its repo link.
5. Check the bad-fit headlines below before you design. `bad-fits.md` has the evidence.
6. Then search the live registry, because it grows daily: `swamp extension search <term>`.

Every file path in this skill is relative to the skill root.

## Find the shape

| I want to… | Shape file | Core move |
|---|---|---|
| Drive a SaaS, cloud or self-hosted app through its API or CLI | `api-wrappers.md` | One type per resource; read and sync methods plus an idempotent `ensure`; auth from a vault |
| Run commands on hosts, VMs, boards or devices (SSH, serial, USB, MQTT) | `hosts-and-devices.md` | Declare the fleet once; one result resource per host per run |
| Inventory what exists, adopt brownfield resources, or detect drift | `discovery-and-drift.md` | Sweep into resources; compare desired with actual; plan before adopt |
| Check, audit or sample something and report on it (incl. CVE hunts) | `audits-and-reports.md` | Collect read-only, rate findings, render a report extension |
| Combine several sources into one score, ranking or decision | `fuse-and-score.md` | Read other behaviors' data; compute a score with reasons; emit candidates |
| Allow, block or approve before something happens, or prove a step happened | `gates-and-approvals.md` | Dry-run or plan by id, `manual_approval`, `assert`, evidence records |
| Move an item through stages (issue, cert, release, request) or fire on time | `lifecycles-and-state-machines.md` | Stages and transitions as versioned data; timers and triggers |
| Run coding agents, LLMs or reviewers inside a repeatable process | `agents-in-workflows.md` | Coordination in a workflow; the agent gets one typed step |
| Send messages, page people, or start runs from inbound events | `notify-and-webhooks.md` | Deduplicated outbox; webhook triggers a workflow |
| Store secrets or `.swamp` data somewhere new | `vault-and-datastore-providers.md` | Implement the provider interface; lock with fencing tokens |
| Add a method to an existing type, or compose types | `extending-types.md` | Extend `@swamp/...` types instead of cloning them |
| Put a UI on Swamp data | `apps.md` | An `apps` extension over serve |
| Build tooling for Swamp itself (extension upkeep, triage, skills packs) | `swamp-tooling.md` | Swamp observing its own runs and extensions |

**Audit or fuse?** One read-only source per target and a verdict per target is an audit; a score per item from two or more behaviors' data is a fuse.

**Many designs combine two shapes.** Open the one that owns the final decision first (usually a gate or a lifecycle), then the one that feeds it. Toys, demos and tests are listed in `projects/other.md`. Public repos that hold a Swamp repo or extension but are not in the registry are in `projects/outside-registry.md`. Outside catalogs and community channels are in `more-indexes.md`.

## Known bad fits (headlines)

Swamp in general:

- A one-line cron job or a stable short script: leave it alone.
- Open-ended, exploratory work: explore in the agent, then encode the repeatable part.
- A general-purpose agent as the runtime: keep LLM touch points small, inside behaviors.
- Wrapping a CLI or API in `command/shell`, or going around a behavior with raw curl: write or extend a typed behavior.
- Building before searching the registry.
- Grepping `.swamp/` for data: use `swamp data query`.
- Procedure kept in skills and prompts: put it in behavior methods.
- Reusing someone else's workflow unchanged: reuse types, write your own workflow.
- One workflow that owns everything: split substrate from service.
- Type-check, `validate` or the quality score taken as proof: run against a real target.
- Naming a behavior file `*_test.ts`.
- Testing the source, not the bundle.
- Parallel calls to one behavior: one fan-out method, or separate behaviors.
- Shelling out to `swamp` from inside a method: use `context.runModel()`.
- Long runs from a blocking CLI: use serve schedules, webhooks or triggers.
- `rollbackOnFailure` on methods that touch the outside world.
- Secrets in inputs, literals or `env`: pass vault names.
- Auto-definitions for anything shared: commit explicit definitions.
- Expecting account-free tooling: use collective tokens for CI and serve.
- Uncapped load against shared infrastructure.

By shape:

- Agents: a coordinator agent doing the bookkeeping; an agent with tools, private data and outbound messages; investigation without a workflow; plan-act-reflect loops on a cadence.
- Gates: `allowFailure: true` over a data contract; endless adversarial review rounds.
- Lifecycles: certifying every unit of a software factory; slicing work into PRs before seeing the whole.
- API wrappers: idempotency checked against local data; trusting a method's success without reading back.
- Hosts and devices: wrapping the obvious host command; a broker acknowledgement taken as device state; fighting a vendor's approved path; interactive bootstrap under a restarting service.
- Discovery and drift: reading an inventory diff from a partial listing.
- Audits: a scanner that returns clean on what it did not search.
- Notify: a notifier that reports "nothing happened"; webhooks over plain HTTP.
- Providers: one large shared index over a slow uplink; an untested datastore backend under swarm load.
- Extending types: forking a shared extension across collectives before trying upstream.
- Tooling: unchecked plugin manifests; watching scheduled work only in aggregate.

Evidence and links for every item: `bad-fits.md`.
