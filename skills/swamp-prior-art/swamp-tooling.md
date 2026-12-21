# Shape: Tooling for Swamp Itself

Snapshot 2026-12-20. Pull counts and scores are from the registry on that date. Pulls include automatic dependency and auto-resolve fetches, so they measure use by other repos, CI and serve, not merit.

**Use when** the thing you automate is Swamp: finding out why a behavior or workflow broke, noticing a scheduled workflow that stopped firing, keeping a monorepo of extensions fresh and well scored, auditing what an extension's code can reach, checking serve health and token expiry, installing serve and workers, generating CLAUDE.md from live state, or shipping agent skills that teach an agent to use your behaviors.

## The shape

```
Swamp already records itself: run history, @swamp/method-summary and @swamp/workflow-summary data,
  definitions, manifests, telemetry, the registry API
  → a read-only behavior reads that record (queryData, dataRepository, files, the CLI, the registry)
  → classify with explicit unknowns ("unrecorded" is not "none", "unknown" is not a guess)
  → write one finding resource per target, with a next step
  → optional: a workflow with an approval gate before anything changes (bumps, cleanups)
```

Real code, trimmed from `@sntxrr/swamp-triage` ([source](https://github.com/sntxrr/swamp-triage)). It reads the summary reports every run already leaves behind and never invokes the failing target.

```ts
// extensions/models/swamp-triage/swamp_triage.ts (trimmed)
// Every method run and workflow run leaves a `@swamp/method-summary` or `@swamp/workflow-summary`
// report behind as ordinary versioned model data, on failure as well as success.
export const WORKFLOW_SUMMARY = "report-swamp-workflow-summary-json";
export const METHOD_SUMMARY = "report-swamp-method-summary-json";

export async function readSummaryHeads(context) {
  if (!context.queryData) {
    throw new Error("This swamp runtime does not provide context.queryData ... Upgrade swamp, " +
      "or use `investigate` with a target name.");
  }
  const records = await context.queryData(`name == "${WORKFLOW_SUMMARY}" || name == "${METHOD_SUMMARY}"`);
  for (const rec of records) {
    const bytes = await context.dataRepository.getContent(rec.modelType, rec.modelId, rec.name, rec.version);
    // ... parse, keep the newest head per target
  }
}

// Ordered rules, first match wins: config (a `${{ }}` expression failed, the step never ran),
// auth (401/403: reachable, rejecting the credential), unreachable, timeout, ...
export function classifyError(error, failed = false) {
  const text = (error ?? "").trim();
  if (text === "" && failed) return { category: "unrecorded", matched: false, /* meaning, nextStep */ };
  // ... no rule matched → explicit `unknown`, never a plausible-looking guess
}

// The type stays a string literal here: the registry catalog only lists a behavior whose `type`
// it can read without evaluating code.
export const model = {
  type: "@sntxrr/swamp-triage/investigation",
  version: "2026.10.22.1",
  resources: {
    investigation: { description: "A classified finding for one investigated model or workflow.",
                     schema: InvestigationSchema, lifetime: "infinite" as const, garbageCollection: 20 },
  },
  methods: {
    investigate: {
      description: "Investigate why a model or workflow is failing ... Read-only — never invokes the target.",
      arguments: z.object({
        target: z.string().min(1).describe("Name of the model or workflow to investigate."),
        kind: z.enum(["auto", "model", "workflow"]).default("auto"),
        maxVersions: z.number().int().min(1).max(500).default(60),
      }),
      // execute: read heads → walk back to the last success → classifyError → writeResource("investigation", ...)
    },
  },
};
```

Skills content, from `@keeb/ssh` ([source](https://github.com/keeb/swamp-ssh)): a skill is a folder with a SKILL.md beside the behavior it teaches.

```yaml
# manifest.yaml
manifestVersion: 1
name: "@keeb/ssh"
version: "2026.12.12.1"
models:
  - ssh_host.ts          # extensions/models/ssh_host.ts
skills:
  - ssh                  # .claude/skills/ssh/SKILL.md (name + description frontmatter)
```

Its behavior export is type-annotated, so the registry lists only `skills` for it (see the first field lesson); copy the manifest layout, not the export. Skill lookup order, size limits and the skills-only rule are in `../building-with-swampclub/reference/extensions.md`. Repo instruction files and agent tool setup are in `../building-with-swampclub/reference/repo-and-agents.md`.

## Variants

- **Run triage from recorded summaries.** Domain-free: resolve a target by name at call time, read its history, reconstruct when it broke, classify the error (`@sntxrr/swamp-triage`). Its author chose a behavior over a report because a report is bound to the run it follows and cannot be pointed at an arbitrary past target.
- **Scheduler observability.** Compare what a repo declares (`trigger.schedule`) with what ran; derive the staleness budget from the longest gap a cron can produce, not the average; flag workflows a server is missing (`@magistr/swamp-watch`, emits Prometheus exposition). `@tituscapilnean/automation-check` runs CEL checks over another behavior's latest vs previous data.
- **Extension maintenance loop.** Observe a multi-extension repo, audit dependency freshness, compute quality scores, plan bumps, apply with human approval, then run a quality gate (`@webframp/extension-maintenance` and its `@webframp/extension-maintenance-sweep` workflow).
- **Trust and reach audits.** Gate npm/jsr dependencies of extension behaviors (`@bixu/wheelshop`); record which Deno permissions each behavior's code can reach against what Swamp grants (`@puddleworks/marsh`) and diff that reach across versions (`@puddleworks/extension-upgrade-reach`).
- **Publish checks.** Fingerprint a `push --dry-run` (`@puddleworks/release-fingerprint`); run a README's setup commands as written in a throwaway repo (`@puddleworks/readme-walkthrough`); fail CI when a changed behavior leaves an invariant out of its zod schema (`@bixu/invariant-encoding-check`); score manifest and README 0-100 (`@svendowideit/meta-factory`); list workflows without `maxWallClock` or `maxReruns` (`@puddleworks/workflow-guardrails-check`).
- **Serve and worker operations.** Health and crash-loop detection, secret-looking env vars named without values, token-expiry warnings (`@puddleworks/serve-health`, `serve-env-audit`, `serve-token-expiry`); one re-runnable workflow that installs serve as a systemd user unit with Caddy and OTLP (`@svendowideit/swamp-serve`), worker enrollment (`@svendowideit/swamp-worker`), an orchestrator plus worker fleet (`@webframp/exe-dev/swamp-serve-fleet`).
- **Skills-only packages.** Extensions whose registry content type is only `skills`: `@vcjdeboer/session-suite` (guidance for the session-* suite), `@alvagante/loopq`, `@kea9mfr7zby/bionic`, and the review-lens families classified under `agents-in-workflows.md` (`@atalanta/ts-review-lenses`, `@kneel/eda-review-lenses`). A skills-only extension is valid; list the behavior extension it targets in `dependencies`. Swamp never executes skills.
- **Agent docs from live state.** Write a repo's CLAUDE.md from its workflows, method arguments and query recipes with no LLM (`@keeb/claude-maker`); generate AGENTS.md for Codex from Claude Code config (`@puddleworks/migrate-claude-to-codex`); read Claude Code session transcripts into Swamp data (`@magistr/claude-sessions`).
- **Converters, planners and scaffolds.** Convert a Claude Code skill into workflows, finding registry extensions and scaffolding missing behaviors (`@keeb/skill-converter`); compile requested capabilities into workflow drafts with provenance (`@evrardjp/semantic-orchestrator`); assemble a factory definition from an interview record with a report (`@atalanta/meta-factory`).
- **Benchmarks.** Exercise any datastore with throughput and write-stress workflows using worker-owned behaviors to avoid lock contention (`@webframp/bench-datastore`); compare coding implementers on bounded tasks with hidden verification (`@mgreten/implementer-benchmark`).
- **Views of Swamp.** A repo as one D3 graph (`@bixu/fanboat`), a year-in-review deck from run history (`@dougschaefer/swamp-wrapped`), a release train of owned extensions (`@svendowideit/release-train`), SVG or Mermaid of workflows and state machines (`@taylor/swamp-diagrams`).

## Field lessons

- Keep the behavior export a plain object literal with string-literal `type` and `version`, and put no type annotation on it; write `export const model = { ... } satisfies ...` instead ([publishing](https://swamp-club.com/manual/reference/extensions/publishing#behavior-catalog)). Otherwise the registry runs it but does not list it. `@sntxrr/swamp-triage` says so in a comment. `@keeb/ssh` lists a behavior under `models:` in its manifest and declares `export const model: { type: string; ... } = { ... }`, the annotated form the manual says goes uncatalogued (`uncatalogued-model`); the registry shows only `skills`. `@keeb/grafana` shows the same, and its latest registry diff reads "Removed 1 behaviors. Added 1 skills". Flagships in other shape files with the same problem: `@lint/media-curator`, `@mgreten/notification-outbox`. See `../building-with-swampclub/reference/behaviors.md` and [registry API](https://swamp-club.com/api/v1/extensions/%40keeb%2Fssh/latest).
- Registry grade A/100% does not mean the registry shows your arguments. As of 2026-10, @reset found that the scanner reads source text, not zod, and lists a field written as `name: z.type(` on one line with a string-literal `.describe("...")`: 38 of 258 arguments listed before the fix (reported). The manual does not document this, so check with a read-back test after each push. [write-up](https://reset.dev/blog/what-the-swamp-registry-reads/)
- `swamp extension push --dry-run` JSON shows global arguments only; method arguments need a test that reads the source as the scanner does. @reset, same write-up.
- Do not name a behavior file `*_test.ts`; the loader skips it and consumers see 0 behaviors. @alvagante: "7 releases on day one" chasing it (reported). [write-up](https://example42.com/blog/2026/05/20/hands-in-the-swamp/)
- Report unknowns honestly: unknown errors verbatim, "unrecorded never none". `@sntxrr/swamp-triage`. Separate auth from unreachable: a 403 means the remote is reachable and rejecting the credential, which sends you to the vault, not the network. Same source.
- Serve's scheduler is observable only in aggregate; one chatty workflow masks a dead one. `@magistr/swamp-watch` exists to fill that gap.
- One repo's house standard: @magistr's repo enforces extension quality in CI with five suites (contract-fixture, methods, adversarial, coverage, property) and an allowlist that must shrink. [STANDARD.md](https://github.com/umag/swamp-workspace/blob/main/STANDARD.md)
- One repo's house convention: @webframp's monorepo keeps one root CLAUDE.md and does not commit the per-extension one that `swamp repo init` generates. It ships a license file and `license:`, which the rubric scores. @webframp, repo CLAUDE.md. [repo](https://github.com/webframp/swamp-extensions)
- Test skills like code: score descriptions and route real queries across several models; fail the PR under 90%. @stack72: Sonnet routing run about $2 and 30 s (reported). [write-up](https://stack72.dev/skills-are-context-and-context-needs-tests/)
- A plugin manifest audit found 41 of 43 referenced paths dead and a skill silently clobbered with agent chatter. @mgreten (reported). [write-up](https://matgreten.dev/posts/swamp-fables/)
- Wire Swamp's OpenTelemetry into your own stack, and check that resource attributes reach exported spans. thepotato.tech. [write-up](https://thepotato.tech/posts/configuring-swamp-otel/)
- Pull counts are fetches, not users or quality. The manual has Swamp fetch bundles when an operative "pulls, updates or auto-resolves an extension" ([extension trust](https://swamp-club.com/manual/explanation/extension-trust)). `@keeb/tailscale` and `@keeb/docker` declare `@keeb/ssh` as a dependency ([registry API](https://swamp-club.com/api/v1/extensions/%40keeb%2Ftailscale/latest)), and `@swamp/s3-datastore` shows 1,141,329 pulls. `@keeb/grafana` (95,265) and `@keeb/prometheus` (97) were created the same day; no dependency explains the gap.

## Flagships

**@sntxrr/swamp-triage** ([registry](https://swamp-club.com/extensions/@sntxrr/swamp-triage), [source](https://github.com/sntxrr/swamp-triage), 166 pulls). Investigates why any behavior or workflow is failing from the summaries Swamp already writes: `investigate` one target, `recent` failures in a window (including ones that recovered), `resolve` free alert text to likely definitions. Ordered classification rules with a meaning and a next step per category, secret redaction of recorded errors, and an upgrade entry for every version. Read it for the explicit `unknown` and `unrecorded` categories.

**@webframp/extension-maintenance** ([registry](https://swamp-club.com/extensions/@webframp/extension-maintenance), [source](https://github.com/webframp/swamp-extensions), 101 pulls). Replaces the manual audit, bump, test, PR loop for a repo that publishes many extensions with typed methods (`audit`, `plan-bump`, `apply-bump`, `quality-gate`) and a sweep workflow with an approval gate between plan and apply. Read it with the monorepo's CLAUDE.md for license and scoring rules.

**@magistr/swamp-watch** ([registry](https://swamp-club.com/extensions/@magistr/swamp-watch), [source](https://github.com/umag/swamp-workspace), 54 pulls). `scan` gives each declared schedule an expected period, a staleness budget from the longest cron gap and its last success; `drift` lists declared workflows a server is missing. The same repo holds the five-suite quality standard. Read it for observing serve per workflow instead of in aggregate.

Full list: `projects/swamp-tooling.md`.

Related shapes: `audits-and-reports.md` (the same read-only audit shape, pointed at other systems), `gates-and-approvals.md` (publish and CI gates), `agents-in-workflows.md` (review lenses and agent runners), `apps.md` (dashboards over Swamp), `vault-and-datastore-providers.md` (datastore benchmarks).
