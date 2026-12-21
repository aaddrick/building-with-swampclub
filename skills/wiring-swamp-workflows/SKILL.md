---
name: wiring-swamp-workflows
description: Use when a Swamp workflow step should run only when an earlier step's output says so, two behaviors or methods write the same data, job order seems load-bearing, a step needs human approval, a retry or resume could repeat a side effect, a secret must reach a step, or parallel steps hit the same definition.
---

# Wiring Swamp workflows

Workflow bugs in Swamp are mostly wiring bugs, and each has a primitive built for it.

## What requests leave out

Requests rarely mention secrets, retries or who runs the schedule. These are where workflows go wrong without anyone asking about them.

- **A step that needs a credential** gets it through `${{ vault.get('<vault>', '<key>') }}` in the definition's global arguments or the step's `inputs`. Workflow inputs, literals and `env` are stored in run records, so a secret passed that way is kept unredacted. "Put it in a vault" without the `vault.get` line leaves it unwired.
- **A step that changes an outside system** can run twice. A retry or resume re-runs the failed step and what follows, not what came before (*tested*), so a guard reading an earlier "is there work?" step is stale on resume; a bare "applied" flag skips every later run. A guard that holds reads the target's current state, or a record the step itself writes, keyed to the plan it applied. An upsert method lets a half-finished apply repeat.
- **Two writers on one data name**: across runs the later write wins; within one method run Swamp refuses the second write, after the first is stored (*tested*). `data.latest` takes the instance name a method writes, not its spec name. A required reference with `.?` turns a missing upstream into an empty value instead of a failure.
- **A schedule, webhook or approval** binds only under `swamp serve`; a local `swamp workflow run` walks past a gate. A step skipped by its guard fails both `succeeded` and `completed` for the steps after it, so anything chained to an optional step is skipped with it (*tested*); `or: [succeeded, skipped]` or `not: failed` runs after a skip.

`swamp workflow validate` doesn't check that a method works, or that a schedule's required inputs are supplied (`trigger.inputs`). Only a run against a real or test target shows either. *Tested* means confirmed on swamp 20261220.234414.0.

## Symptom to primitive

| Symptom | Use | Not |
|---|---|---|
| A step should run only when earlier output says so | A step `guard`: CEL in `${{ }}`, where **truthy skips the step**. Write the skip condition, the inverse of the old "send when" | A notifier's own `when` or filter option. The gate belongs to the decision, so it survives a change of notifier |
| Job order "must not change" because a later step reads data an earlier one wrote | Give each writer its own data name, and read it with `data.latest("<behavior>", "<name>")` | Comments that say "don't reorder". Two specs writing one name means the later write silently wins |
| A person must approve before an irreversible step | A `manual_approval` step between prepare and commit, with a timeout, under `swamp serve` | An approval prompt inside a method, or a gate tested only with a local `swamp workflow run`, which walks past it |
| A retry or resume could repeat a side effect | A guard reading state the step changes: `data.latest('<t>','applied').?attributes.?digest.orValue('') == data.latest('<t>','plan').attributes.digest`, where apply writes `applied` with the plan's digest; or a `model.method(...)` read of the target | The decision step's guard (`!hasDrift`): a resume doesn't refresh it |
| A model picks which of several actions to run | Record the pick as validated data, then dispatch: a guard per option, or a nested workflow named by the pick | A `methodName` read from data: it resolves at run start, before the pick exists |
| Several steps target one definition in parallel | One fan-out method, or separate definitions. Steps on one definition wait on its lock | Expecting parallelism from `forEach` over one definition |
| A check over gathered state should fail the run | Data steps collect, then an `assert` step that depends on them judges | Failing inside the collecting method |

Details and manual links: [workflows](../building-with-swampclub/reference/workflows.md), [data and CEL](../building-with-swampclub/reference/data-and-cel.md). If that folder isn't installed beside this one, use the live manual at https://swamp-club.com/manual. When the official `swamp` skill is available, use it for exact syntax.
