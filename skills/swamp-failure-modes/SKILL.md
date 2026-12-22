---
name: swamp-failure-modes
description: Use when reviewing, critiquing or approving a Swamp workflow, behavior type, definition, extension or automation plan, before it ships or after it misbehaves; when asked to review this, check whether it's safe, or find what's wrong with a workflow.
---

# How Swamp designs break

A Swamp design can validate cleanly and still be wrong. This is a catalog of the ways designs break, by construct: what in the files gives it away, what breaks, and the fix. The question it answers is how what this plugin knows applies to the design in front of you. Facts marked *tested* were confirmed on swamp 20261220.234414.0; the rest come from the manual (https://swamp-club.com/manual), and the manual wins on conflict.

## What validation doesn't check

`swamp workflow validate` passes a workflow whose behaviors don't exist, whose `assert` CEL fails on real data, whose schedule supplies no required inputs, and whose methods fail at run time (*tested*). `swamp doctor extensions` catches a type that won't load: missing method descriptions, resources without `lifetime` and `garbageCollection` (*tested*). Neither proves the design works; only a run against a real or test target does.

## Across files

Each file can be right on its own and the set still wrong. For every workflow, list what it shares with the other workflows, lifecycles and people driving by hand: definitions, vaults, data names, a checkout or other outside target. Then ask what happens when two of them run at once, and when the shared thing is down.

| In the files | What breaks | Fix |
|---|---|---|
| One definition named by two workflows, or by a schedule and a lifecycle or person driving by hand, where a method runs for minutes (an agent session, a build, a backup) | The lock is per definition and held for the whole run. The other caller waits about 60 s, then fails with a lock timeout. It looks intermittent, since it needs an overlap | A definition per caller, same type and arguments. If both also touch one checkout or host, that needs its own protection |
| A failure alert whose credential comes from the same vault, token or host as the job it reports on | What breaks the job breaks the alert. With `allowFailure: true` on the alert step, the run fails and nobody is told | A failure record written as data with no secrets, in its own job, or an alert channel with a separate credential. Add a freshness check that doesn't depend on the failing jobs |

## Steps and dependencies

| In the files | What breaks | Fix |
|---|---|---|
| Steps with no `dependsOn` between them | They run in parallel. An `assert` or reader can see the previous run's data | `dependsOn` the producer |
| `condition: completed` | Runs after the dependency failed, on its partial or missing output | `succeeded`, unless it's cleanup |
| A step depending with `succeeded` (or `completed`) on a step that has a guard | When the guard skips, the dependent is skipped too, and so is everything chained after it (*tested*). A required step silently never runs | `or: [succeeded, skipped]` or `not: failed` when a skip is fine |
| Step `dependsOn` naming a step in another job | Step dependencies are same-job only | Depend on the job, read its data |
| `forEach` whose iterations depend on each other | Iterations run independently, in parallel up to the limit | Put the loop inside the behavior |
| Several steps on one definition, expected in parallel | One lock per definition: they queue | Separate definitions, or one fan-out method |
| `methodName` or `behaviorType` read from `data.latest(...)` | Resolves at run start: the first run fails on missing data, later runs use the previous run's value (*tested*) | A guard per option, or a `workflow` task named from data (resolves when the step runs) |

## Guards and gates

| In the files | What breaks | Fix |
|---|---|---|
| A guard read as "run when" | Truthy **skips**. An inverted guard acts only when nothing needs doing | Write the skip condition; `!` to run only when something holds |
| A side-effecting step with no guard | A retry or resume repeats the effect. Crash recovery needs `--acknowledge-unknown` | A guard that's truthy once the work is done |
| That guard reads the decision step's data (`!hasDrift`) or a bare "applied" flag | Resume re-runs the failed step and later ones, not earlier ones, so the decision data is stale and the effect repeats (*tested*). A bare flag skips every later run | Read the target's current state, or a record the step writes keyed to what it applied |
| An irreversible step with no `manual_approval` before it | Nothing stops it | A gate between prepare and commit, with a `timeout` |
| A gate or schedule with no serve host named | Gates bind only serve-driven runs; a local run walks past. Only serve fires schedules, timers and triggers | Name what runs `swamp serve` |
| `autoResume: true` with post-gate steps that need resume inputs | Auto-resume passes no inputs: the step fails or uses the run's original values | Read a fixed vault key instead |
| Assert `expr` wrapped in `${{ }}` | It's raw CEL; validate rejects it | Remove `${{ }}` (only `message`, `guard` and inputs use it) |

## Data

| In the files | What breaks | Fix |
|---|---|---|
| Two methods or specs writing one data name, in separate runs | The later write wins; reads by name and by spec disagree | One data name per spec |
| One method writing one instance name twice in a run: two specs, or a snapshot and a copy both keyed by the same id | Refused with `Duplicate data instance name`, after the earlier write is stored and after any outside call the method made (*tested*). A token minted before the second write is lost | Distinct names, e.g. `secret-<id>` beside `<id>` |
| `data.latest("<b>", "<x>")` where `<x>` is the spec name and the method writes `writeResource("<x>", "main", ...)` | `data.latest` takes the instance name (the second argument), not the spec name. The step fails at run time on "found no data record"; validate passes (*tested*) | The instance name, or `data.findBySpec` for every record of a spec |
| A `sync`, `refresh` or `delete` method that writes a fresh snapshot with some fields hard-coded or blank | Every write is a whole new version, and `data.latest()` returns only the newest. Fields the earlier version held, such as where a secret was delivered, are gone after a routine sync | Read the previous version and carry those fields forward, or keep them in their own resource |
| `.?` or `.orValue()` on data that must exist | A missing upstream becomes an empty value instead of a failure | `.`; `.?` only for data that is truly optional |
| A duration lifetime on data another workflow or a later run reads | Lifetime counts from creation; GC deletes every expired version, the latest too (*tested*), and `data.latest()` returns nothing | `infinite`, or a lifetime longer than the slowest reader |
| `data:` retention on data that records provisioned state | An idle behavior loses its data | Only for reproducible data |
| Ephemeral output read after resume, or from an expensive step | A crash or resume loses it | `workflow` lifetime |
| A whole `data.latest()` record passed as an input | The method gets the record, not the field | Select `.attributes.<x>` |

## Methods and types

| In the files | What breaks | Fix |
|---|---|---|
| A method with no `kind` on a type with a lifecycle | No `kind` counts as mutating; a mutating method with no transition is always refused. `swamp behavior type describe` lists `methodsWithoutTransition` | Add a transition, or `kind: "read"` |
| A workflow step calling a lifecycle-gated method without a guard | Fails on `wrong_state` | Guard with `data.lifecycleState()` |
| A `throw` between an outside effect (payment, create, send) and `writeResource`: a non-2xx check, a parse, a rethrown error | The effect may have happened, and nothing records it. Reports miss it, and a rerun does it twice | Write the record first, with the real status, error body and any receipt, then throw. Name the record in the error, and say to check the outside system before retrying. Cover every exit after the call, not only timeouts |
| A state machine, lifecycle or hand-written phase check, where a failed or partial check moves to a state that only accepts a full pass | No method can run the check again. The way out is editing state by hand | Let the check run again from that state, or add a transition back. Walk each state with a failed result and name the next legal method |
| `rollbackOnFailure: true` on a method that calls an outside system | A failure discards the record of a change that did happen | Leave it off |
| `context.runModel` in a method a step places on a worker (`target`, `labels`, `platform`) | Unavailable remotely: returns `{ ok: false }`, never throws (*tested*). If the code only logs it, the step succeeds having done nothing | Run that step on the orchestrator, or chain steps |
| `runModel` result not checked | It never throws | Check `result.ok` |
| A step on a worker calling an outside API | A dropped socket re-runs it | `writes: true` |
| A secret field without `.meta({ sensitive: true })` | Stored in cleartext | Mark it, and supply it with `vault.get` |
| `Deno.Command` without `clearEnv: true` | The child inherits `SWAMP_API_KEY` and other secrets | `clearEnv: true`, pass only what it needs |

## Secrets and input

| In the files | What breaks | Fix |
|---|---|---|
| A secret as a workflow input, resume input, literal or `env` | Stored in run records, unredacted | `${{ vault.get('<vault>', '<key>') }}` in the definition or step `inputs`; pass vault and key *names* as inputs |
| A nested workflow whose `vaults` list isn't a subset of the parent's | Nesting only narrows: the child is refused the vault (*tested*) | Add the vault to the parent's list |
| An input spliced into a `command/shell` `run` as an argument | Not injection: it reaches the shell as one quoted word (`__SWAMP_IN_<n>`) | Nothing, as a shell matter |
| Input in command position, under `eval` or `sh -c`, or raw inside a URL, form body or JSON | It runs as code, or adds fields | Pass via `env` and validate; encode for the target format |
| `${{ input.x }}` | The typo passes through as literal text | `inputs` |

## Triggers

| In the files | What breaks | Fix |
|---|---|---|
| A schedule on a workflow with required inputs and no `trigger.inputs` | The fire has no inputs, or takes schema defaults (a `dryRun: true` default makes every scheduled run a dry run, *tested*). Validate doesn't catch it | `trigger.inputs`; precedence is caller, then `trigger.inputs`, then defaults |
| A schedule with no `catchUp` where a missed slot matters | A slot missed while serve was down never runs | `trigger.catchUp` |
| Lifecycle schedule triggers relied on to catch up, or a failed firing expected to retry | They fire at most once and don't retry | A workflow with `catchUp`; repair with `lifecycle set` |

## Fit and prior art

`command/shell` is for a one-off command. Several `command/shell` definitions for variants of one CLI, a script beside the repo, or raw curl around a behavior mean a typed behavior with one method per action ([manual](https://swamp-club.com/manual/explanation/behaviors-types-and-methods#the-built-in-commandshell-type)). Before a new type, the registry (`swamp extension search`) may already have one. Whether the job belongs in Swamp at all: judging-swamp-fit. What to search and what a near miss looks like: swamp-prior-art.

Depth and manual links for each construct: [workflows](../building-with-swampclub/reference/workflows.md), [data and CEL](../building-with-swampclub/reference/data-and-cel.md), [behaviors](../building-with-swampclub/reference/behaviors.md), [lifecycles](../building-with-swampclub/reference/lifecycles.md), [vaults](../building-with-swampclub/reference/vaults.md), [serve and remote](../building-with-swampclub/reference/serve-and-remote.md). A design that hits none of these can still be wrong, and one that's sound is worth saying so.
