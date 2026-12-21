# Reference: Behavior Lifecycles

State machines on behavior types: declaring and attaching them, the gate, records, repair, timers and triggers, and how workflows read lifecycle state.

Snapshot 2026-12-20. The live manual wins on conflict: https://swamp-club.com/manual/reference/extensions/lifecycles and https://swamp-club.com/manual/reference/extensions/lifecycle-timers-and-triggers

## Contents

1. When to use a lifecycle
2. The lifecycle block
3. Transitions, final states, validity
4. The gate
5. Records: `_lifecycle` and `_lifecycle_intent`
6. Add a lifecycle to your own type
7. Attach a lifecycle to a type you do not own
8. Adopt existing behaviors
9. Read state
10. Branch a workflow on state
11. Repair state and refusal codes
12. Timers
13. Triggers
14. Load checks
15. How firings run
16. Principals, grants, stopping firings
17. See what ran
18. Known limits
19. Common mistakes

---

## 1. When to use a lifecycle

A lifecycle is a property of a behavior type: its states, its initial state, and which method moves it from which state to which. Swamp refuses a method run from the wrong state and records every move as versioned data. It adds no new kind of object. https://swamp-club.com/manual/explanation/behavior-lifecycles

| Need | Use |
|---|---|
| A thing that moves through stages, where a method is wrong in some stages (approve before submit, apply before plan) | Lifecycle on the type |
| An ordered set of steps run together, with data chaining | Workflow |
| A human sign-off inside one run | `manual_approval` step (see `reference/workflows.md`) |
| A move that depends only on time in a state | Lifecycle timer |
| A method run on a cron for every behavior in some states | Lifecycle schedule trigger |
| A move when this or another behavior reaches a state | Lifecycle transition trigger |
| A workflow step that must not fail when the state forbids its method | `guard` with `data.lifecycleState()` |
| A cron run of a whole pipeline | Workflow `trigger.schedule` |

A lifecycle gate holds for every caller (CLI, workflow step, serve, timer, trigger). A workflow guard only protects that workflow.

## 2. The lifecycle block

Declared as `lifecycle` on `export const behavior` (or attached through `export const extension`). `lifecycle` is a reserved property. https://swamp-club.com/manual/reference/extensions/lifecycles#the-lifecycle-block

```ts
import { z } from "npm:zod@4";

export const behavior = {
  type: "@tutorial/article",
  version: "2026.12.13.1",

  lifecycle: {
    states: ["draft", "in_review", "approved"],
    initial: "draft",
    final: ["approved"],
    transitions: {
      submit: { from: ["draft"], to: "in_review" },
      approve: { from: ["in_review"], to: "approved" },
      reject: { from: ["in_review"], to: "draft" },
    },
  },

  methods: {
    submit: {
      description: "Send the article for review",
      arguments: z.object({}),
      async execute(_args, context) {
        context.logger.info("Submitted for review");
        return {};
      },
    },
    // approve, reject ...
    status: {
      description: "Show the article's state",
      kind: "read",
      arguments: z.object({}),
      async execute(_args, context) {
        context.logger.info(`The article is ${context.lifecycle.state}`);
        return {};
      },
    },
  },
};
```

Source: https://swamp-club.com/manual/tutorials/your-first-lifecycle

| Field | Type | Required | Notes |
|---|---|---|---|
| `states` | `string[]` | yes | Each once. |
| `initial` | string | no | State with no record. Default: first of `states`. Cannot be final. |
| `final` | `string[]` | no | Default: states no transition leaves. |
| `transitions` | `Record<method, {from, to?}>` | yes | Keyed by method name. |
| `adopt` | `(context) => Promise<string \| undefined>` | no | Section 8. |
| `timers` | `{in, after, run, maxLate?}[]` | no | Section 12. |
| `triggers` | `{on, in?, run}[]` | no | Section 13. |

## 3. Transitions, final states, validity

| Transition field | Notes |
|---|---|
| `from` | `string[]` or `"*"`. Required with no default, on purpose: a forgotten `from` must not mean "anywhere". `"*"` = every state except final ones. |
| `to` | Target state. Omitted: the method keeps the state (and writes no record). |

- One method moves to at most one state. Split multi-outcome methods: `approve` and `reject`, not `review`.
- A transition whose `from` lists a final state may still run from it (`reopen`). Final is "the usual path ends here", not a lock.
- Derived final states: states no transition leaves (a transition leaves a state when its `to` differs and its `from` lists the state or is `"*"`). If the first state has no way out, it becomes final and the lifecycle is refused: `Initial state "new" cannot be final.`
- Write `final` explicitly when an end state has a way out (`closed` with `reopen`), or it will not be derived as final.

Valid when: states are unique; `states` holds `initial` and every final state; `initial` is not final; every `from`/`to` names a state; every non-final state has a transition that may run from it and moves elsewhere (a transition without `to` does not count). An invalid lifecycle is refused whole, listing every problem, with `lifecycle_invalid`:

```
Error: Method "ship" on "o1" is refused: Extension "extensions/behaviors/order_lifecycle.ts" attaches an invalid lifecycle to behavior type "@acme/order": State "new" is not final but no method moves out of it.
```

https://swamp-club.com/manual/reference/extensions/lifecycles#validity

## 4. The gate

| Method `kind` | Gated | Moves state |
|---|---|---|
| `read`, `list` | no | never |
| `create`, `update`, `delete`, `action`, or no `kind` | yes | when its transition has `to` |

- A mutating method with no transition is always refused. `swamp behavior type describe` flags it with a `!` line: `! comment changes data but has no transition, so it never runs`. Give it a transition or `kind: "read"`.
- The gate runs after the behavior lock, before pre-flight checks and before remote dispatch. A refused run does no work.
- `--skip-checks`, `--skip-check`, `--skip-check-label` do not bypass it.

Decision order for a mutating method:

1. Lifecycle unusable (invalid, attached twice, attacher failed to load): `lifecycle_invalid`
2. `_lifecycle` record unreadable: `lifecycle_changed`
3. `_lifecycle_intent` unreadable: `lifecycle_changed`
4. Unsettled intent with no record, run gone: `lifecycle_transition_lost`
5. `adopt` failed: `lifecycle_invalid`
6. Recorded state not in `states`, or owner differs: `lifecycle_changed`
7. No transition, or `from` excludes the state: `wrong_state`
8. Transition with `to` on a step placed on a remote worker: `lifecycle_remote_unsupported`

```
$ swamp behavior run my-article approve --json
{
  "error": "Method \"approve\" cannot run on \"my-article\" in state \"draft\". Methods allowed from it: submit (to \"in_review\").",
  "code": "wrong_state"
}
```

https://swamp-club.com/manual/reference/extensions/lifecycles#the-gate

## 5. Records: `_lifecycle` and `_lifecycle_intent`

`_lifecycle` is a reserved data item. One version per transition or repair. A failed run writes nothing. A transition with `to` writes a version even when `to` equals the current state.

| Field | Notes |
|---|---|
| `state` | After the move. |
| `previousState` | Before; `null` if unreadable. |
| `method` | `null` for a hand repair. |
| `lifecycleOwner` | Lifecycle that wrote it. |
| `transitionedAt` | ISO 8601. |
| `runId` | Absent for a repair. |

`_lifecycle_intent` is written before a transitioning method body runs (`runId`, `method`, `from`, `to`, `startedAt`, `settled`). If the body throws, it is settled. If the process dies between body and record, the next mutating run sees an unsettled intent and refuses with `lifecycle_transition_lost` instead of repeating the work. On v3 datastores the intent commits on its own before the body; the record commits with the run's other data.

Methods cannot write either item; `data delete` and `data rename` refuse them with `lifecycle_reserved`. Both names are reserved only for types that have a lifecycle.

Find records: `swamp data query 'modelName == "<behavior>" && name == "_lifecycle"'`. Records written before Swamp tagged them with the behavior name are missed by that query; use `swamp behavior lifecycle history`, `swamp data versions <behavior> _lifecycle`, or a query by `modelId`. https://swamp-club.com/manual/explanation/behavior-lifecycles#lost-transitions

## 6. Add a lifecycle to your own type

```ts
export const behavior = {
  type: "@acme/ticket",
  version: "2026.12.13.1",
  lifecycle: {
    states: ["open", "in_progress", "closed"],
    initial: "open",
    final: ["closed"],
    transitions: {
      start: { from: ["open"], to: "in_progress" },
      close: { from: ["open", "in_progress"], to: "closed" },
      reopen: { from: ["closed"], to: "open" },
    },
  },
  methods: { /* start, close, reopen, show (kind: "read") */ },
};
```

Then check the graph:

```
$ swamp behavior type describe @acme/ticket
Lifecycle:
  Owner: @acme/ticket
  States: open, in_progress, closed
  Initial: open
  Final: closed
  Transitions:
    start open → in_progress
    close open, in_progress → closed
    reopen closed → open
  ! comment changes data but has no transition, so it never runs
```

Mark report-only methods `kind: "read"` so they run in every state. Method bodies and checks read `context.lifecycle.state`. Existing behaviors start in `initial`; use `adopt` if they are further along. https://swamp-club.com/manual/how-to/extensions/add-a-lifecycle

## 7. Attach a lifecycle to a type you do not own

```ts
// extensions/behaviors/deploy_approval.ts
export const extension = {
  type: "@acme/deploy",
  select: { tags: { env: "prod" } },
  lifecycle: {
    states: ["unplanned", "planned", "applied"],
    initial: "unplanned",
    final: ["applied"],
    transitions: {
      plan: { from: ["unplanned", "applied"], to: "planned" },
      apply: { from: ["planned"], to: "applied" },
    },
  },
};
```

| Field | Notes |
|---|---|
| `type` | One type or a list of exact types. No patterns. A list requires `lifecycle` and refuses `methods`, checks and resources. |
| `lifecycle` | The block. |
| `select` | `{ name?, tags? }`. `name`: exact, `*`, or trailing-`*` prefix (`prod-*`). `tags`: every listed tag must match. Both given: both must match. Requires `lifecycle`. |
| `methods` | Methods to add. Not with a list `type`. |

Which lifecycle applies:

| Situation | Result |
|---|---|
| Type has its own | Own wins; attachment ignored with a warning. |
| Exactly one usable attachment selects it | That one. |
| None selects it | Ungated; records kept. |
| Two or more select it | Mutating methods refused, `lifecycle_invalid`, naming both. |
| Attachment invalid, or its extension failed to load | Mutating methods refused, `lifecycle_invalid`. |

Read and list methods run in every case. `swamp doctor extensions` lists every refused lifecycle and exits 1.

Owner: a type's own lifecycle is owned by the normalized type; an attached one by the pulled extension name (`@acme/change`) or the source path (`extensions/behaviors/change_control.ts`). Renaming the attaching file, or changing a definition's name or tags so another lifecycle selects it, changes the owner and refuses mutating runs with `lifecycle_changed` until repaired. Removing an attachment ungates the type and keeps its records.

Limit that does not fail closed: Swamp finds attachers by reading source. A lifecycle built by spread, computed key or a value from elsewhere is invisible; if that extension also fails to load, its types are not refused. Write the block literally. https://swamp-club.com/manual/how-to/extensions/attach-a-lifecycle

## 8. Adopt existing behaviors

```ts
adopt: async (context) => {
  const order = await context.readResource("order");
  return order?.status;
},
```

- Runs only while a behavior has no `_lifecycle` record. Returns a state or `undefined` (= `initial`).
- Context: `behavior {id, name}`, `readResource(name, version?)`. Frozen; no write, vault or run handle. Sensitive fields read as their vault reference.
- Throwing or returning a value outside `states`: mutating methods refused with `lifecycle_invalid`, `behavior get` shows `state: null` with the error. It does not fall back to `initial`.
- `behavior get` marks `State: paid (adopted)`. The first transition records the adopted state as `previousState`; `adopt` is not called again.

https://swamp-club.com/manual/how-to/extensions/adopt-existing-behaviors

## 9. Read state

| Command | Shows |
|---|---|
| `swamp behavior get <b> [--json]` | `lifecycle {state, adopted?, since, isFinal, allowedMethods[{method,to}], owner, select?, pendingTransition?, error?}` plus timers |
| `swamp behavior get <b> --with-lifecycle-graph` | Adds `graph {owner, select, states, initial, final, transitions, methodsWithoutTransition, transitionsWithoutMethod, timers, triggers}` |
| `swamp behavior type describe <type>` | The type's graph, timers, triggers; `attachedLifecycles` when several selective attachers exist |
| `swamp behavior lifecycle history <b> [--limit 1..500] [--before N]` | `_lifecycle` versions newest first; `setByHand`, `nextBefore` for paging |
| `swamp behavior search --state <s1,s2\|unknown> [--adopt]` | Behaviors in those states; `(no record)` = initial |
| `context.lifecycle.state` | In method bodies and checks |
| `data.lifecycleState("<b>")` | In definitions, workflow inputs, guards |

```
$ swamp behavior lifecycle history my-article
Lifecycle history: my-article (@tutorial/article)
  v5 2026-12-18T22:21:48.933Z draft → in_review by submit
  v4 2026-12-18T22:21:48.411Z in_review → draft set by hand
  v3 2026-12-18T22:21:48.165Z draft → in_review by submit
```

`search --state` notes (https://swamp-club.com/manual/how-to/find-behaviors-by-lifecycle-state):
- Without `--adopt`, a behavior with no record reads as `initial` even when `adopt` would place it elsewhere. `--adopt` calls `adopt` once per such behavior.
- `unknown` lists behaviors whose state cannot be determined, with the reason (`lifecycle_changed`, `lifecycle_invalid`, ...).
- A state no lifecycle declares prints `Warning: No lifecycle in this repo declares the state "in_reveiw"...`.
- Takes no lock; sees this checkout's catalog as of its last sync. Cannot combine with `--workspace` or `--all-workspaces`.
- Through `--server`, results are filtered to behaviors you may read; `--adopt` runs only where you may run.

## 10. Branch a workflow on state

Guard the step so the workflow skips a method the state would refuse instead of failing:

```yaml
jobs:
  - name: main
    steps:
      - name: start
        description: Start work, unless the ticket is past open
        guard: "${{ data.lifecycleState('t1') != 'open' }}"
        task:
          type: behavior
          behavior: t1
          methodName: start
```

- Guard truthy = skip, so write the condition under which the step must not run.
- `data.lifecycleState()` returns the state, `initial` before the first record, the `adopt` result, or `null` for a type with no lifecycle. With `!= 'open'`, `null` skips the step.
- It fails the workflow (does not guess) on `lifecycle_type_unloaded`, `lifecycle_invalid`, `lifecycle_changed`, `lifecycle_state_unreadable`.
- A step whose method moves state cannot be placed on a remote worker (`lifecycle_remote_unsupported`). Run it locally.

https://swamp-club.com/manual/how-to/branch-a-workflow-on-lifecycle-state

## 11. Repair state and refusal codes

```bash
swamp behavior lifecycle set <behavior> <state> [--server <url>] [--json]
```

Writes a `_lifecycle` record with `method: null`, settles an unsettled intent, runs under the lock. Clears `wrong_state`, `lifecycle_changed`, `lifecycle_transition_lost`; can move a behavior out of a final state; arms timers. JSON: `state`, `previousState`, `settledRunId`, `clearedUnreadableIntent`. Through serve needs `write` on the behavior (`admin` for restricted types); `run` does not imply it. https://swamp-club.com/manual/how-to/repair-a-behaviors-lifecycle-state

Lost transition: check what the method actually did, then set that state. If the work did not finish, set the state it started from and run it again.

```
$ swamp behavior run my-article approve
Error: "my-article" has a lost transition: method "approve" started at 2026-12-14T16:33:49.568Z to move it from "in_review" to "approved", but its transition was never recorded. Method "approve" is refused so that work is not run again. Set the state the behavior is really in with: swamp behavior lifecycle set my-article <state>

$ swamp behavior lifecycle set my-article approved
Lifecycle set: my-article (@tutorial/article)
  State: in_review → approved
  Cleared: the lost transition of run 7b30fef8-6af7-4510-80cc-f4ba29ae5d82
```

| Code | Raised by | Cause | Repair |
|---|---|---|---|
| `wrong_state` | `behavior run` | No transition from current state; message lists allowed methods | Run an allowed method |
| `lifecycle_changed` | `behavior run`, `data.lifecycleState()` | State not in `states`, owner differs, or record/intent unreadable | `behavior lifecycle set` |
| `lifecycle_invalid` | `behavior run`, `data.lifecycleState()` | Invalid or unusable lifecycle, or `adopt` failed | Fix lifecycle/`adopt`, or `lifecycle set` |
| `lifecycle_transition_lost` | `behavior run` | Body finished, record never written | `lifecycle set` with the real state |
| `lifecycle_remote_unsupported` | `behavior run`, workflow steps | Method with `to` placed on a worker | Run locally |
| `lifecycle_reserved` | `data delete`, `data rename` | Target is a lifecycle record | `lifecycle set` |
| `lifecycle_state_unknown` | `lifecycle set` | State not in `states` | Name a real state |
| `lifecycle_absent` | `lifecycle set` | Type has no lifecycle | None |
| `lifecycle_not_selected` | `lifecycle set` | No attached `select` matches | Change name/tags or `select` |
| `lifecycle_type_unloaded` | `data.lifecycleState()` | Type not loaded | Install or pull the extension |
| `lifecycle_state_unreadable` | `data.lifecycleState()` | Record unreadable | `lifecycle set` |

https://swamp-club.com/manual/reference/extensions/lifecycles#refusal-codes

## 12. Timers

A timer runs a transition when a behavior has been in a state for a set time. https://swamp-club.com/manual/reference/extensions/lifecycle-timers-and-triggers#timers

```ts
lifecycle: {
  states: ["draft", "in_review", "escalated", "approved", "published"],
  initial: "draft",
  final: ["published"],
  transitions: {
    submit: { from: ["draft"], to: "in_review" },
    escalate: { from: ["in_review"], to: "escalated" },
    approve: { from: ["in_review", "escalated"], to: "approved" },
    reject: { from: ["in_review", "escalated"], to: "draft" },
    remind: { from: ["in_review", "escalated"] },
    publish: { from: ["approved"], to: "published" },
  },
  timers: [
    { in: "in_review", after: "72h", run: "escalate", maxLate: "1d" },
  ],
  triggers: [
    { on: { schedule: "0 18 * * 1-5" }, in: ["escalated"], run: "remind" },
    { on: { transition: { to: "approved" } }, run: "publish" },
  ],
},
```

| Field | Notes |
|---|---|
| `in` | State the behavior must be in. |
| `after` | Duration, at least `1m`. Units `m h d w mo y`. |
| `run` | A transition that may run from `in` and moves to another state. |
| `maxLate` | Optional, at least `1m`. A firing later than this past due is skipped `too_late`. Keep it well above 5 minutes (serve can take that long to notice a transition it did not make). |

- Due = `after` past the `transitionedAt` of the latest `_lifecycle` record. Every transition with `to` restarts the clock, even back into the same state. A method without `to` leaves it running.
- No record = not armed. A timer on the initial state with no transition back into it never arms on its own; `swamp behavior lifecycle set` arms it. `doctor extensions` reports this as `timer_never_armed`.
- Several timers on one state: the first to fire leaves the state; the rest skip as `stale`.
- After a restart or leader change, an overdue timer fires once, late, or skips as `too_late`.

`swamp behavior get` shows `Timers: (only swamp serve fires them)`, `Next: escalate at <time>`, and per timer `armed`/`dueAt` or `not armed`. https://swamp-club.com/manual/how-to/extensions/add-a-lifecycle-timer

## 13. Triggers

| Field | Notes |
|---|---|
| `on` | `{ schedule: "<cron>" }` or `{ transition: { to, type?, target? } }`. |
| `in` | States of the behavior `run` runs on. Optional for schedule and other-type triggers (default: every state `run` may run from); refused for same-type transition triggers. |
| `run` | A transition of this lifecycle. |

Schedule trigger: cron read in the serve host's zone (no time zone setting). At each slot it runs `run` once on every behavior of the type in an `in` state. Give the method a transition even if it keeps the state (`remind: { from: [...] }`). No catch-up. https://swamp-club.com/manual/how-to/extensions/add-a-schedule-trigger

Same-type transition trigger: `{ on: { transition: { to: "approved" } }, run: "publish" }`. `run` must be able to run from `to` and move elsewhere. Leave out `in`.

Other-type transition trigger: declared on the type that reacts. `target` is one `${{ }}` over `self` (the behavior that changed: `id`, `name`, `version`, `tags`, non-sensitive `globalArguments`) giving one definition name or a list.

```ts
triggers: [
  {
    on: {
      transition: {
        type: "@tutorial/article",
        to: "published",
        target: "${{ self.globalArguments.announcement }}",
      },
    },
    in: ["waiting"],
    run: "prepare",
  },
],
```

```bash
swamp behavior create @tutorial/announcement launch-note
swamp behavior create @tutorial/article my-article --global-arg announcement=launch-note
```

https://swamp-club.com/manual/how-to/extensions/add-a-transition-trigger

## 14. Load checks

An invalid timer or trigger makes the lifecycle invalid (`lifecycle_invalid`, every issue listed). Issue names do not appear in output; the messages do.

| Issue | Cause |
|---|---|
| `timer_state_unknown` | `in` not in `states` |
| `timer_method_unknown` | `run` not a transition |
| `timer_not_from_state` | transition cannot run from `in` |
| `timer_keeps_state` | no `to`, or `to` is `in` |
| `timer_after_invalid`, `timer_max_late_invalid` | unparseable or under `1m` |
| `duplicate_timer` | same `in` and `run` twice |
| `trigger_state_unknown` | same-type `to` or an `in` state unknown |
| `trigger_method_unknown` | `run` not a transition |
| `trigger_not_from_state` | cannot run from `to` (same type) or an `in` state |
| `trigger_keeps_state` | no `to`, or moves into the firing `to` |
| `trigger_cycle` | same-type triggers fire each other in a cycle |
| `trigger_schedule_invalid` | bad cron |
| `trigger_target_missing` / `_invalid` / `_unexpected` | other-type without `target`; `target` not one `${{ }}`; same-type with `target` |
| `trigger_in_unexpected` | same-type transition trigger with `in` |
| `duplicate_trigger` | two triggers fire alike and run the same method |

An unknown key under `on` (e.g. `target` beside `schedule`) fails the schema check instead; the type does not load and `swamp doctor extensions` names the key. https://swamp-club.com/manual/reference/extensions/lifecycle-timers-and-triggers#load-checks

## 15. How firings run

| Rule | Value |
|---|---|
| Fired by | The `swamp serve` holding the datastore writer lease. Never the CLI or a follower. |
| Check interval | 30 s, one firing at a time. |
| Sees transitions made on the leading serve | next check (about 30 s) for triggers; at once for a timer's own firing |
| Sees transitions from other processes (CLI on a shared datastore, and for timers any run it did not make) | within about 5 minutes |
| Where the method runs | On the serve, never a worker |
| Lock and gate | Same as any run; writes the same `_lifecycle` record |

https://swamp-club.com/manual/explanation/lifecycle-timers-and-triggers

- Compare-and-run (timers): the firing carries its anchor record version; under the lock, a newer record means the behavior moved on and the firing skips as `stale`. This makes duplicate or late timer firings harmless, so a timer runs even if its claim fails.
- At most once (triggers): a trigger claims the event (slot, or the record that reached `to`) before running; failed claim = `claim_failed`, not run. A trigger may be missed, never doubled.
- A failed firing is not retried. Repair with `swamp behavior lifecycle set`. Only a firing whose lock was busy, or stopped before its method started, is retried.
- Every `_lifecycle` version is offered to triggers, oldest first, at most the newest 50 per check; older ones are skipped and audited as `behavior.lifecycle.trigger.versions_skipped`.
- A new leader's first check fires transitions from up to 15 minutes before it took the lead.
- Trigger chains: each triggered run counts one deeper; past 10 it skips as `trigger_chain_too_deep`. The count resets on restart. Same-type cycles are refused at load; cross-type cycles are only reported by `doctor extensions`.
- A single timer cannot loop (it must leave its state); timer cycles across states are allowed and bounded by the 1-minute minimum `after`.

## 16. Principals, grants, stopping firings

| Fires as | Default grant | Covers |
|---|---|---|
| `service:lifecycle-timer` | `builtin:lifecycle-timer-default` | `run` on any behavior (`model:`) |
| `service:lifecycle-trigger` | `builtin:lifecycle-trigger-default` | `run` on any behavior (`model:`) |

Defaults apply under `--auth-mode token` and `oauth`; under `none` every firing runs. They exclude admin-only types. A deny grant overrides:

```yaml
grants:
  - subject: "service:lifecycle-timer"
    effect: deny
    actions: [run]
    resource: "model:*"
```

Stop everywhere on a serve: `swamp serve --no-lifecycle-timers --no-lifecycle-triggers`, or `lifecycle-timers: false` / `lifecycle-triggers: false` in `.swamp/serve.yaml`. Restart is required; `swamp serve reload` keeps the running setting. A timer that came due while off fires once later, or skips `too_late`. A denied firing holds no claim, so it can fire once the grant is removed. There is no per-type pause. https://swamp-club.com/manual/how-to/stop-lifecycle-timers-and-triggers

## 17. See what ran

Needs an `audit` block in serve's config and `admin` on `access:audit`. https://swamp-club.com/manual/how-to/see-what-lifecycle-timers-and-triggers-ran

```bash
swamp audit log --server ws://127.0.0.1:9090 --category execution [--json]
swamp audit log --server ws://127.0.0.1:9090 --category access --outcome denied
```

Filter by `--category`; `--action` does not match these entries.

| Action | `detail` |
|---|---|
| `behavior.lifecycle.timer.fire` | `timer=<in>:<run>`, `in`, `run`, `anchorVersion`, `dueAt`, `lateMs`, `runId`, `errorCode` |
| `behavior.lifecycle.timer.skipped` | `timer`, `reason`, `anchorVersion`, `dueAt` |
| `behavior.lifecycle.trigger.fire` | `trigger`, `event`, `run`, `depth`, `runId`, `errorCode` |
| `behavior.lifecycle.trigger.skipped` | `trigger`, `event`, `reason`, `message` |

Skip reasons: `stale`, `wrong_state`, `transition_pending`, `claimed`, `too_late` (timers), `paused` (reserved, never written), `remote_unsupported`, `claim_failed`, `trigger_chain_too_deep`, `target_missing`, `target_invalid`, `target_failed` (triggers).

A firing's run has `initiatedBy: service:lifecycle-timer` or `service:lifecycle-trigger`, but `triggeredBy: manual`. Use `initiatedBy` to tell firings from people (`swamp behavior history <b>`).

`swamp doctor extensions` advisory findings (`lifecycleFindings`, never fail the check): `timer_cycle`, `trigger_cycle` (cross-type), `timer_never_armed`.

```
⚠ 2 lifecycle timer and trigger finding(s) (advisory, not failures):
    • @acme/ticket: Timers move a behavior around "open" -> "waiting" -> "open" forever, once every 216h at the soonest.
    • @acme/ticket: Timer on "new" running "triage" never arms: "new" is the initial state and no transition returns to it; it arms only after behavior lifecycle set.
```

## 18. Known limits

Most fail closed (next run refused, not repeated). https://swamp-club.com/manual/explanation/behavior-lifecycles#known-limits

- A remote step whose method moves state is refused before dispatch.
- In-flight runs are known only within one process: a `swamp` subprocess running a mutating method on the same behavior from inside a transitioning method is refused as a lost transition.
- Two nested runs on the same behavior that start together both pass the gate; one records, the next run is refused.
- Attachers built dynamically are invisible to the source reader (does not fail closed).
- Schedule triggers: no catch-up; a slot between taking the lead and the first check is skipped.
- A state passed through between two rereads (about 5 minutes for outside transitions) may not be seen by timers.
- No draining at shutdown: a firing stopped after its method started counts as failed.

## 19. Common mistakes

| Mistake | Fix |
|---|---|
| Leaving `from` out, expecting "any state" | `from` is required. Use `"*"` for every non-final state. |
| One `review` method that approves or rejects | Split into one method per outcome. |
| Report method with no `kind` | It is gated and refused. Set `kind: "read"` or `"list"`. |
| Mutating method with no transition | Always refused. Add a transition (with no `to` if it keeps the state). |
| Forgetting `final` on an end state that has `reopen` | It is not derived as final. Write `final` explicitly. |
| Running a method again after `lifecycle_transition_lost` | Check what happened, then `swamp behavior lifecycle set` to the real state. |
| Deleting `_lifecycle` data to "reset" | Refused (`lifecycle_reserved`). Use `lifecycle set`. |
| Renaming an attaching extension file | Changes the owner; behaviors refuse with `lifecycle_changed`. Repair each with `lifecycle set`. |
| Two extensions attaching to overlapping definitions | Mutating methods refused. Narrow `select` so exactly one applies. |
| `adopt` that writes, calls vault, or falls back silently | Context is read-only. Return a real state or fix it; unknown values refuse. |
| Expecting timers or triggers to fire from the CLI | Only the leading `swamp serve` fires them. |
| Timer on the initial state of fresh behaviors | Never armed without a record. `lifecycle set`, or add a transition back into it. |
| `maxLate: "2m"` | Outside transitions can take about 5 minutes to be seen; the firing skips `too_late`. Use a larger value. |
| Timer whose `run` keeps the state | Refused at load (`timer_keeps_state`). |
| Expecting a failed firing to retry | Not retried. Read the audit log and repair with `lifecycle set`. |
| Expecting schedule triggers to catch up | They do not. Use a workflow with `trigger.catchUp` if missed slots matter. |
| Placing a transitioning step on a remote worker | `lifecycle_remote_unsupported`. Run it locally. |
| Workflow step calling a gated method without a guard | The step fails on `wrong_state`. Guard with `data.lifecycleState()`. |
| Telling firings from people by `triggeredBy` | It reads `manual`. Use `initiatedBy`. |
| `--action` filter on `swamp audit log` for firings | Does not match. Filter with `--category execution`. |
