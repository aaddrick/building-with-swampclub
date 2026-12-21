# Shape: Fuse Several Sources into One Score or Decision

Snapshot 2026-12-20. Pull counts and scores are from the registry on that date. Pulls include automatic dependency and auto-resolve fetches, so they measure use by other repos, CI and serve, not merit.

**Use when** one answer needs evidence from several systems: keep or drop a movie from Radarr, Seerr, Tautulli and Plex; whether to hang laundry from several forecasts; total AI spend across Bedrock, Vertex and Azure; a confidence score for a reliability claim; a weekly decision queue; a desired DNS list merged from manual, discovered and static entries.

**Fuse or audit?** Fuse when one score per item comes from two or more behaviors' data. Audit (`audits-and-reports.md`) when one read-only source per target yields a verdict per target.

Evidence is thin: most flagships here are hobby projects with tens to low hundreds of pulls. Read them for the pattern, not as proof it holds at scale.

## The shape

```
producers: one behavior per source, each with its own sync/read method → its own versioned resource
  → scorer: reads their latest data (CEL data.latest in the definition, or readModelData/queryData in code)
           never calls the source systems itself
  → per-item score = sum of named terms, with a breakdown and a human-readable reason per term
  → emit: scores, candidates under a threshold, items an override shields, and a summary
  → a separate executor (often dry-run, cooling period) or a report acts on the candidates
```

Real code, trimmed from `@lint/media-curator` ([source](https://github.com/sock-lint/swamp-extensions/tree/main/media-curator)). Producers feed the scorer through global arguments bound with CEL; the scorer returns a score, a breakdown and reasons.

```yaml
# models/@lint/media-curator/media-curator.yaml  (definition; binding form taken from the type's own
# argument description, which names the producer `radarr-default`; renamed here to match the workflow)
name: media-curator
globalArguments:
  # The name in data.latest must equal the behavior the sync step runs, or the scorer reads null or stale data.
  radarrDefault: ${{ data.latest("radarr", "inventory").attributes }}
  seerrRequests: <PLACEHOLDER: data.latest of your Seerr behavior>
  tautulliHistory: <PLACEHOLDER: data.latest of your Tautulli behavior>
```

```ts
// media-curator.ts (trimmed)
function scoreOne(m, instanceLabel) {
  const breakdown = { provenance: 0, watchHistory: 0, reviews: 0, protectionTag: 0 /* ...more terms */ };
  const reasons: string[] = [];
  // Protection tag: explicit user opt-out, a bonus large enough to dominate every other signal.
  const matchedTag = (m.tagNames ?? []).find((t) => protectionSubs.some((s) => t.toLowerCase().includes(s)));
  if (matchedTag) { breakdown.protectionTag = 200; reasons.push(`+200 protected by Radarr tag "${matchedTag}"`); }
  const playCount = watchByKey.get(`${normalizeTitle(m.title)}|${m.year ?? ""}`)?.playCount ?? 0;
  if (playCount > 0) {
    const v = Math.min(thresholds.watchMaxBonus, playCount * thresholds.watchPerPlayBonus);
    breakdown.watchHistory = v; reasons.push(`+${v} watched ${playCount}× in Plex`);
  }
  const score = breakdown.provenance + breakdown.watchHistory + breakdown.reviews + /* ... */ breakdown.protectionTag;
  return { title: m.title, sizeOnDisk: m.sizeOnDisk, score, breakdown, reasons };
}
// "Natural" score ignores the protection bonus, so shielded items are reported, not hidden.
const natural = (s) => s.score - s.breakdown.protectionTag;
const wouldDrop = scored.filter((s) => natural(s) <= thresholds.dropCandidateMaxScore);
const candidates = wouldDrop.filter((s) => s.breakdown.protectionTag === 0);
const protectedDrops = wouldDrop.filter((s) => s.breakdown.protectionTag > 0);
// writeResource("scores"), ("drop_candidates"), ("protected_drops"), ("summary")
```

```yaml
# workflows/weekly-media-refresh/workflow.yaml (trimmed; the source uses the stored form
# `type: model_method, modelIdOrName:`, shown here as `type: behavior, behavior:`)
name: '@lint/weekly-media-refresh'
jobs:
  - name: sync                       # producers are parallel steps in one job: no dependsOn between them
    steps:
      - { name: radarr-sync,   task: { type: behavior, behavior: radarr,   methodName: sync } }
      - { name: seerr-sync,    task: { type: behavior, behavior: seerr,    methodName: sync } }
      - { name: tautulli-sync, task: { type: behavior, behavior: tautulli, methodName: sync } }
  - name: score
    dependsOn: [{ job: sync, condition: { type: succeeded } }]
    steps:
      - { name: media-curator-score, task: { type: behavior, behavior: media-curator, methodName: score } }
  - name: clean
    dependsOn: [{ job: score, condition: { type: succeeded } }]
    steps:
      - name: media-cleaner-apply
        task: { type: behavior, behavior: media-cleaner, methodName: applyDrops, inputs: { apply: false } }
```

Data functions and their deferred evaluation are in `../building-with-swampclub/reference/data-and-cel.md`; `readModelData`, `queryData` and `findResource` for code are in `../building-with-swampclub/reference/behaviors.md`.

## Variants

- **Keep/drop curator with an executor.** Score and candidates in one behavior, deletion in another with a deny list, cooling period and per-run cap (`@lint/media-curator` → `@lint/media-cleaner`, `@lint/tv-curator` → `@lint/tv-cleaner`). The bundled workflow runs the cleaner with `apply: false` until a bake period ends.
- **Recommendation from personal history.** Rank unwatched or upcoming items against your own record (`@lint/plex-recommender` taste profile, `@svendowideit/zwift`, `@aaronge/fpl-autopilot`). `@svendowideit/huggingface` ranks models against local hardware and downloads at a pinned revision.
- **Small household score.** A few public signals into one verdict per time slot (`@aaronge/can-i-hang-my-washing-out`: morning and afternoon drying suitability from free forecast data).
- **Cost and usage roll-up.** Normalize several vendors into one ledger (`@webframp/ai-usage` across Bedrock, Vertex, Azure and Anthropic; `@webframp/aws-cost-audit` combines Cost Explorer, inventory and networking into a savings report; `@webframp/claude-cost-reconciliation` matches an invoice line to a vendor total).
- **Coverage matrix.** Join two audit lenses into one per-account matrix (`@jentz/aws-integration-coverage` from StackSet and IAM-role audits; `@jentz/aws-rds-reservation-coverage` running vs reserved).
- **Confidence with decay.** Evidence ages out: `@mellens/rave` scores reliability claims with exponential decay, a claim lifecycle and falsification detection, from GitHub and Prometheus evidence.
- **Explicit ranking and decision queues.** Declared scales, weights and missing-data policy; recommendation-only output that a human acts on (`@mgreten/bottleneck-ranking`, `@mgreten/weekly-decision-queue`, `@mgreten/repeated-friction`).
- **Watch, fuse, emit on change.** Poll several feeds, fingerprint the merged condition, emit only when it changes (`@mgreten/road-trip-risk-watch`, `@mgreten/local-safety-watch`, `@magistr/funda-search`). Pairs with `notify-and-webhooks.md`.
- **Desired list for a reconciler.** Merge several sources into one deduped desired state, then hand it to a converge behavior (`@lint/dns-policy`).
- **Fusion inside a report.** A workflow-scope report joins each step's output and dispatches by `modelType` (`@webframp/operator-briefing`, `@mccormick/fleet`, `@sntxrr/restic-readiness`). Use this when the fused view is read-only and never feeds another behavior.

## Field lessons

- The scorer never talks to the source systems. It reads their data with `data.latest(...)` and emits a per-item score with a breakdown. @lint: the pipeline runs in about a minute (reported). [write-up](https://gist.github.com/sock-lint/0331f1e5b458dc165e43758f37ecf940)
- Before a destructive step, the executor checks the target's identity against the thing it will delete. @lint: in one dry run, 3 of 16 drop candidates had a Radarr `imdbId` that did not match the file's folder tag; the cleaner now refuses on mismatch (reported, same write-up).
- Add an override for false positives the inputs still get wrong, and keep it dominant. @lint: a keep-forever tag worth +200, paired with a hard refuse in the cleaner. Report shielded items separately so the override is visible.
- Decide what a missing signal means before you weight it. "Never watched" means different things in a queue and in a collection. @lint, same write-up: a -10 penalty for non-English originals "immediately flagged ~50 things" and was deleted. @mgreten makes the missing-data policy explicit in `@mgreten/bottleneck-ranking`.
- Producer and scorer share only the resource shape, never internals. @lint. Consumers read named data, so producers can change freely. @alvagante. [write-up](https://alvagante.com/ai-engineer/blog/2026-07-02-building-abnormalia-with-swamp-3/)
- Compose through data by default; use `context.runModel()` only when a method must branch on another behavior's result in the same run. Manual: [behavior-to-behavior invocation](https://swamp-club.com/manual/explanation/behaviors-types-and-methods#behavior-to-behavior-invocation).
- Run producers in parallel (steps in one job, or separate jobs) and make the scorer depend on them with `succeeded`; a scorer on stale input is worse than no score. Pattern from `@lint/weekly-media-refresh`; manual: [why DAGs](https://swamp-club.com/manual/explanation/the-workflow-execution-model#why-dags-not-scripts).
- Keep every reason string next to its number. A score without reasons cannot be argued with, and the human approving deletions needs the "why". `@lint/media-curator` writes `reasons[]` per item; `@mgreten/hermes-interest-signals` calls its output "transparent".
- Fail or mark unavailable when a source is partial, never score from it as if complete. `@derek/aws/inventory-extras` refuses to classify from a partial listing; `@webframp/operator-briefing` renders a failed fetch as "unavailable", never zero.
- Keep recommendation and action apart. Most fusers here are recommendation-only; a separate executor with a dry-run default, cooling period or approval does the change (`gates-and-approvals.md`).
- Use deterministic code for the pick and an LLM only where text must be read. `@adam/trip-planner`: the LLM extracts, a deterministic picker chooses. [paper](https://swamp-club.com/behavior)

## Flagships

**@lint/media-curator** ([registry](https://swamp-club.com/extensions/@lint/media-curator), [source](https://github.com/sock-lint/swamp-extensions/tree/main/media-curator), 65 pulls). Fuses Radarr (two instances), Seerr, Tautulli and Plex data into a per-movie keep score with eight named terms and a reason per term, then emits `scores`, `drop_candidates`, `protected_drops` and `summary`. A bundled weekly workflow syncs the producers in parallel, scores, and runs `@lint/media-cleaner` in dry-run. The author's write-up covers the scoring choices and the one deletion the cleaner refused. Its behavior export is type-annotated, so the registry does not list it as a behavior; write `export const model = {...} satisfies ...` instead ([publishing](https://swamp-club.com/manual/reference/extensions/publishing#behavior-catalog)). Sibling: `@lint/tv-curator` (62 pulls) with an ended-and-unwatched penalty.

**@mellens/rave** ([registry](https://swamp-club.com/extensions/@mellens/rave), 139 pulls). Confidence scoring for software reliability claims: exponential decay, a claim lifecycle, evidence gathered from GitHub and Prometheus, falsification detection and readiness gating. Read it for time-decayed scores and for a score that feeds a lifecycle gate. No public repo is listed.

**@aaronge/can-i-hang-my-washing-out** ([registry](https://swamp-club.com/extensions/@aaronge/can-i-hang-my-washing-out), [source](https://github.com/aaron-dernley/can-i-hang-my-washing-out), 37 pulls). The smallest readable example: free forecast data in, a morning and afternoon suitability score out. Start here before reading the curator.

Full list: `projects/fuse-and-score.md`.

Related shapes: `audits-and-reports.md` (the producers are often audits), `gates-and-approvals.md` (the executor that acts on candidates), `notify-and-webhooks.md` (emit on change), `agents-in-workflows.md` (LLM extraction before a deterministic pick).
