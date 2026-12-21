# Shape: Apps on Swamp

Snapshot 2026-12-20. Pull counts and scores are from the registry on that date. Pulls include automatic dependency and auto-resolve fetches, so they measure use by other repos, CI and serve, not merit.

**Use when** people need a page over Swamp data instead of a CLI: a fleet map that ranks what needs action, a requirements tracker people click through, a federation dashboard, a review canvas, a year-in-review of runs, a homelab control panel that starts a workflow.

## The shape

```
behaviors and workflows write versioned data (the app never collects anything itself)
  → app folder extensions/apps/<folder>/: app.yaml + a bun build (dist/index.html)
  → app.yaml grants only what the page calls: capabilities (data:read ...), run: [workflows], methods: [per behavior]
  → page reads with data.query, refreshes on change notices, writes only by running a granted workflow or method
  → swamp serve / the dashboard hosts it in a sandboxed frame; a consumer pulls, then `swamp app approve`
```

Real configuration from three extensions. The official dashboard reads only; the community tracker acts through one workflow; the fleet page reads by type through an allowlist.

```yaml
# @swamp/serve-hub: extensions/apps/serve-hub/app.yaml  (read-only, federation hub)
name: "@swamp/serve-hub"
title: "Serve hub"
entry: dist/index.html
bridge: 1
platform: "1.6"                       # federation:read arrived in platform 1.6
capabilities: [federation:read, data:read]
run: []
methods: []
```

```yaml
# @puddleworks/capture: extensions/apps/capture/app.yaml  (acts only through a workflow)
name: "@puddleworks/capture"
title: "Capture"
entry: dist/index.html
bridge: 1
platform: "1.4"
# The app reads Capture's requests and people with data.query and hears of changes with
# data.subscribe. It takes steps only by running the @puddleworks/capture-app-step workflow,
# which acts as the person serve says started the run. It runs no method itself.
capabilities: [data:read]
run: ["@puddleworks/capture-app-step"]
methods: []
```

```ts
// @jpisgeek/fleet-command: src/shared/reads.ts (trimmed). The only module that talks to Swamp.
// data:read is app-wide, so this allowlist keeps each view to its own records. Reads are by TYPE,
// never by behavior name, because adopters name their own behaviors.
export const ALLOW = {
  hosts: { "@jpisgeek/fleet-status-monitoring": ["state"], "@jpisgeek/host-health": ["summary"] },
  quest: { "@jpisgeek/quest-board": ["rankings"] },
} as const;

export function predicateFor(module: string, type: string, spec: string): string {
  if (!isAllowed(module, type, spec)) throw new Error(`read not allowed: ${module} ${type}/${spec}`);
  return `modelType == "${type}" && specName == "${spec}"`;
}

export function useRecords(module, type, spec) {
  const predicate = predicateFor(module, type, spec);
  const sort = { field: "createdAt", direction: "desc" as const };
  const first = useRequest("data.query", { predicate, limit: PAGE_SIZE, sort });  // @swamp-club/app-sdk/react
  const { version } = useDataChanges({ types: [type] });                          // refetch on change notices
  // ... page with nextCursor up to a cap; say "more records than shown" when truncated
}
```

Manifest: `apps:` lists folder names (`apps: [serve-hub]` and `apps: [capture]` for the first two above). Build with `bun install && swamp app build`; commit `bun.lock`. Capabilities, platform minors, limits and approval are in `../building-with-swampclub/reference/extensions.md`; serve grants are in `../building-with-swampclub/reference/serve-and-remote.md`.

## Variants

- **Read-only dashboard over a serve or a federation.** `@swamp/serve-hub` (fleet map, member table, per-member history from data versions) and `@swamp/instance-sbom` (an SBOM per serve instance, read on the hub). Both ask for `federation:read` and `data:read` and write nothing.
- **Domain app that acts through one workflow.** The page holds no method grants; every change goes through a granted workflow that records who started it (`@puddleworks/capture`). This keeps the audit trail in Swamp's run history.
- **App with method grants.** `methods` names one behavior, its type and the methods the page may run; the app may run only those while the type matches. `@swamp/piper/samples` grants `synthesize` on `@swamp/piper/speak` and `check`, `install_voice` on `@swamp/piper/setup`. Use it when a workflow is too heavy for a click.
- **Allowlisted read layer.** One module builds every predicate from a reviewed (type, spec) list and denies credential-looking specs, so a later edit fails closed (`@jpisgeek/fleet-command`).
- **App beside a collector in one extension.** `@magistr/sbom` ships behaviors that scan images, directories, repos and hosts plus an app to browse results; `@gklijs/axoniq` ships behaviors, workflows, reports, skills, webhooks and an app.
- **Teaching demos.** `@puddleworks/cosmic-swamp` (Cosmic Python allocation domain with lost-update protection) and `@mimor/game-of-life` (each generation stored as data, the app renders it) show behaviors, workflows and an app together.
- **Official samples.** `@swamp/voxtype/samples` records a clip in the dashboard (`microphone`, platform `"1.7"`) and grants only `transcribe_audio` on `@swamp/voxtype/transcribe`; `@swamp/piper/samples` speaks typed text. Sources under [swamp-club/swamp-extensions](https://github.com/swamp-club/swamp-extensions).
- **File-reading studio.** `@swamp/stagecraft` ships a studio app with `files:read` and `files` patterns over factory YAML and skills (platform 1.8).
- **UIs outside the apps content type.** Several community "apps" are terminal panels or HTML report views, not `apps` packages: `@jpisgeek/herdr-swamp-layout` and `@jpisgeek/rex-herdr` (approvals and runs in a terminal app), `@jpisgeek/dashboard-report-view` (a fetch-handler factory for an existing host; starts no server), `@bixu/fanboat` (D3 graph of a repo), `@dougschaefer/swamp-wrapped` (year-in-review deck from run history), and `lazyswamp`, a TUI that is not an extension ([repo](https://github.com/Dieterbe/lazyswamp)).

## Field lessons

- Grant only what the page calls: each workflow under `run`, each behavior's methods under `methods`. Manual: [publish an app](https://swamp-club.com/manual/how-to/extensions/publish-an-app).
- Grant the narrow method, not the convenient one. `@swamp/voxtype/samples` grants `transcribe_audio` (base64 audio only) and not `transcribe`, because `transcribe` also takes a host path "which an app must not be able to have read" (comment in its app.yaml).
- `platform` must be at least the platform of every capability named, or push and the registry refuse the app. `federation:read` needs `"1.6"`, `microphone` `"1.7"`, `files:read` `"1.8"`. Manual: [app reference](https://swamp-club.com/manual/reference/extensions/app#platform).
- Approval is a separate admin step: `swamp app approve` shows what the app asks for and needs `admin` on `access:swamp/app-approval`; a version that asks for more needs approval again. Viewers under serve need `read` on `access:swamp/apps/<name>`. Manual, same page.
- An app can send anything it reads to any HTTPS site. If it calls an external site, name the site and what it sends in the README. Manual, same page.
- `data:read` is app-wide. If a page should see only some records, narrow it in your own code, as `@jpisgeek/fleet-command` does with an allowlist and a deny list for credential-like specs.
- Read by type, not by behavior name; adopters name their own behaviors. @jpisgeek, `fleet-command` source.
- Use the link helper (`useAppLink`) for in-app links; a bare `href` to the page URL loads the dashboard inside the frame, which serve refuses, and the app disconnects. Manual: [links](https://swamp-club.com/manual/reference/extensions/app#links).
- Releases without app support install the extension without its apps and fail on an apps-only extension. Manual: [app reference](https://swamp-club.com/manual/reference/extensions/app#swamp-release-requirement).
- Apps on `swamp serve` can start real operations: @jamesakeech triggers a Talos upgrade from a homelab dashboard app. [video](https://www.youtube.com/watch?v=dXYcPHhjQtM)
- A human-in-the-loop review canvas lets the human gate while the agent keeps working (`@stateless/review`, a behavior that serves a local page, not an `apps` package). [registry](https://swamp-club.com/extensions/@stateless/review)
- Evidence is thin. Six community extensions and five official ones declare `apps` in the registry; no field write-up reports numbers.

## Flagships

**@swamp/serve-hub** ([registry](https://swamp-club.com/extensions/@swamp/serve-hub), [source](https://github.com/swamp-club/swamp-extensions/tree/main/serve-hub), 855 pulls). The official read-only dashboard for a serve federation hub: a pannable fleet map with members in rings by status, a filterable member table, and a panel per member with configuration, instances, check-ins, extensions, worker counts and a history timeline built from data versions. Its README says exactly which requests it sends and which grants viewers need. Read it for the smallest correct `app.yaml` and an honest "what it sends" statement. How-to: [view your fleet in the serve hub app](https://swamp-club.com/manual/how-to/swamp-serve/view-your-fleet-in-the-serve-hub-app).

**@puddleworks/capture** ([registry](https://swamp-club.com/extensions/@puddleworks/capture), [source](https://github.com/puddle-works/puddleworks-capture), 200 pulls). A requirements tracker built as behaviors, workflows and an app: requests, discussion, versioned specs, agreement, delivery and acceptance tests, all kept as Swamp data. The app has no method grants and acts only through the `@puddleworks/capture-app-step` workflow, which acts as the person serve says started the run. Read it for a full domain app whose writes stay auditable.

**@jpisgeek/fleet-command** ([registry](https://swamp-club.com/extensions/@jpisgeek/fleet-command), [source](https://github.com/jpisgeek/slog-bog/tree/main/fleet-command), 4 pulls). An apps-only, read-only page that ranks what needs action from fleet-status, host-health and quest records written by other behaviors. Low pulls, but read `src/shared/reads.ts` for the allowlisted read layer, capped paging and change-driven refetch.

Full list: `projects/apps.md`.

Related shapes: `audits-and-reports.md` (the records an app shows), `gates-and-approvals.md` (approval from a page or chat button), `swamp-tooling.md` (dashboards over Swamp itself), `lifecycles-and-state-machines.md` (domain apps over lifecycle data).
