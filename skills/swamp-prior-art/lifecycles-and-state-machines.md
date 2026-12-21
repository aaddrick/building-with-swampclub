# Shape: Lifecycles and State Machines

Snapshot 2026-12-20. Pull counts and scores are from the registry on that date.

**Use when** a thing moves through stages and some actions are wrong in some stages: an issue from triage to merge, a work item through a software factory, a certificate or token from issue to renew to revoke, a release from plan to rollout, a requirements spec from draft to agreed, a parcel or order to delivery, a fact from proposed to active.

## The shape

```
behavior type declares: states, initial, final, transitions (method → from → to)
  → every mutating method passes the gate: wrong stage → refused (wrong_state), no work done
  → each move is written as a versioned `_lifecycle` record (method, when, from, to, run id; the person is on the run record)
  → timers move a behavior that sat too long in a state; triggers react to schedules or transitions
  → workflows read data.lifecycleState() and skip, rather than fail, a step the stage forbids
  → a human repairs with `swamp behavior lifecycle set`, which is itself recorded
```

Use a lifecycle when correctness depends on stage; use a workflow when it depends on order. A lifecycle gate holds for every caller (CLI, workflow, serve, timer, trigger, an agent after context loss); a workflow only orders its own steps (`../building-with-swampclub/reference/lifecycles.md`).

Sketch: a change request with an approval stage, a review timeout and a publish trigger. The block is built from the manual's lifecycle and timer reference (https://swamp-club.com/manual/reference/extensions/lifecycles, https://swamp-club.com/manual/reference/extensions/lifecycle-timers-and-triggers). Placeholders are in `<angle brackets>`.

```ts
// extensions/behaviors/change_request.ts
import { z } from "npm:zod@4";

export const behavior = {
  type: "@<collective>/change-request",
  version: "2026.12.20.1",
  lifecycle: {
    states: ["draft", "planned", "in_review", "escalated", "approved", "applied", "abandoned"],
    initial: "draft",
    final: ["applied", "abandoned"],
    transitions: {
      plan:     { from: ["draft", "planned"], to: "planned" },        // re-plan before submitting
      submit:   { from: ["planned"], to: "in_review" },
      escalate: { from: ["in_review"], to: "escalated" },
      approve:  { from: ["in_review", "escalated"], to: "approved" }, // one outcome per method:
      reject:   { from: ["in_review", "escalated"], to: "planned" },  // approve and reject, not "review"
      apply:    { from: ["approved"], to: "applied" },
      remind:   { from: ["in_review", "escalated"] },                 // no `to`: keeps the state
      abandon:  { from: "*", to: "abandoned" },
    },
    timers: [{ in: "in_review", after: "72h", run: "escalate", maxLate: "1d" }],
    triggers: [{ on: { schedule: "0 9 * * 1-5" }, in: ["escalated"], run: "remind" }],
  },
  methods: {
    // plan, submit, escalate, approve, reject, apply, remind, abandon: each a normal method.
    // Bodies read context.lifecycle.state; approve should record who approved which plan digest.
    status: {
      description: "Show the change request's stage",
      kind: "read",                                   // read/list kinds run in every state
      arguments: z.object({}),
      // deno-lint-ignore no-explicit-any
      async execute(_args: Record<string, never>, context: any) {
        context.logger.info(`State: ${context.lifecycle.state}`);
        return {};
      },
    },
  },
};
```

```yaml
# workflow step: skip, do not fail, when the stage forbids the method
- name: apply-change
  guard: "${{ data.lifecycleState('<change-request>') != 'approved' }}"
  task: { type: behavior, behavior: <change-request>, methodName: apply }
```

Then `swamp behavior type describe @<collective>/change-request` prints the graph and flags any mutating method with no transition. Timers and triggers fire only from the leading `swamp serve`, never the CLI.

## Variants

- **Manual `lifecycle` block on your own type**: Swamp enforces the gate, writes `_lifecycle`, and refuses lost transitions. The sketch above, from the manual's tutorial type. The block appeared in December 2026 ([release notes](https://blog.fi.gy/swamp-release-notes)); no community extension in this snapshot is known to use it.
- **Phase checks in the type's own pre-flight checks**: the type keeps its phase as its own data and a check refuses a method called in the wrong phase. Written before the `lifecycle` block existed. `@swamp/issue-lifecycle` ([source](https://github.com/swamp-club/swamp-extensions/blob/main/issue-lifecycle/extensions/models/issue_lifecycle.ts)).
- **Attach a lifecycle to a type you do not own**: `export const extension` with `select` by name or tags, e.g. a plan/apply lifecycle only on `env: prod` definitions (`../building-with-swampclub/reference/lifecycles.md`).
- **Stages as definition data (generic factory engine)**: the engine ships no lifecycle concepts; stages, transitions, gates, required artifacts, review skills and prompts live in the definition's global arguments. `@swamp/software-factory`, `@adam/software-factory`, `@mgreten/software-factory`, `@swamp/stagecraft`.
- **Driver packet**: a `status` method returns what the agent should do next; `advance` re-validates the gate inside the move; `maxCycles` parks a run for a human. `@adam/software-factory`.
- **Approvals bound to artifact versions, with attempt leases**: an approval names exact artifact versions and digests; attempts carry leases, heartbeats and orphan detection; active runs can migrate when the definition changes. `@mgreten/software-factory`.
- **Explicit state machine with a retry edge, written as data**: `pr_failed → pr_open` on `link_pr`, label sync back to GitHub. `@webframp/github-issue-lifecycle`.
- **Pure DAG state machine with no side effects**: the scheduler (leases, heartbeat, reap, run caps) never touches the filesystem; side effects live in separate actor types. `@magistr/swamp-go-brr`.
- **Propose, review, activate**: knowledge entries become active only after adversarial validation. `@twonines/fact-store`; requirements agreed and accepted per version in `@puddleworks/capture`.
- **Credential and certificate lifecycles**: stage, verify, cut over, revoke; rotation gated on a threshold. `@mgreten/tailscale-oauth-client`, `@sntxrr/gitlab-token`, `@stack72/letsencrypt-certificate`, `@evrardjp/ssh-ca`.
- **Following an outside process**: read-only tracking of stages someone else owns, to delivery or done. `@zhann/dhl-parcel`, `@kneel/dominos`.
- **Agent-guided phases**: an agent and a human move through discovery phases; each phase is typed, resumable state. `@mesgme/control-plane`, `@magistr/arckit`, `@webframp/ddd-guidance`.
- **Harvest at the end of each item**: the last stage writes a lesson into a committed knowledge base the next run reads. `@magistr/issue-lifecycle`, `@magistr/swamp-go-brr`.

## Field lessons

- Enforce phases in the behavior, not in the prompt: a method called in the wrong phase bounces, so the agent cannot skip steps even after context loss. Never auto-approve plans. @stack72, [the lifecycle of a swamp issue](https://stack72.dev/the-lifecycle-of-a-swamp-issue/).
- Every lifecycle rule fails closed: `from` has no default; a mutating method with no transition is refused; ambiguous attachments, a failed `adopt` and a lost transition all refuse. Repair by hand with `swamp behavior lifecycle set`. Manual, [behavior lifecycles](https://swamp-club.com/manual/explanation/behavior-lifecycles).
- Split multi-outcome methods: `approve` and `reject`, not `review`, so the graph and the record stay unambiguous. Manual, same page.
- Timers may repeat harmlessly (compare-and-run); triggers may miss but never double (claim first). Failed firings are not retried. Use a trigger for a side effect that must not repeat. Keep `maxLate` well above five minutes. Manual, [timers and triggers](https://swamp-club.com/manual/explanation/lifecycle-timers-and-triggers).
- A step whose method moves state cannot run on a remote worker (`lifecycle_remote_unsupported`). Run it on the orchestrator. Manual, [lifecycles reference](https://swamp-club.com/manual/reference/extensions/lifecycles).
- A team workflow treats failure as information; an agent lifecycle treats it as something to prevent. Run one inside the other. @webframp, [the workflow collision](https://webframp.com/posts/the-workflow-collision/).
- Give the state machine a transition you can point at when it goes wrong; "easy to reason about" beats clever. @magistr, [the brain](https://magistr.me/blog/swamp-go-brr-the-brain/).
- Re-validate a gate inside the transition and check real run records, not the driver's attestation; park a run after `maxCycles` for human override. `@adam/software-factory` description, [source](https://github.com/adamhjk/swamp-software-factory).
- Do not over-index on receipts and contracts: a fully certified stack-first factory made a ~240-line PR take ~2 days and a 17-PR, ~2,000-line stack take a week (reported). The author scaled back to a reviewable draft. @mgreten, [scaling back the software factory](https://matgreten.dev/posts/scaling-back-the-software-factory/).
- Harvest each item's lesson into a committed knowledge-base entry. Reported: the harvest recorded a measured idle-CPU floor of 25.1% → 8.7%; the post does not state the cause. @magistr, [the ledger under the cage](https://magistr.me/blog/the-ledger-under-the-cage/).
- Split a rotation into stage, verify, cut over, revoke, so a failed verify leaves the old credential live. `@mgreten/tailscale-oauth-client`; `@sntxrr/aws-access-key` verifies by read-back and rolls back if delivery fails.

## Flagships

All three flagships predate the `lifecycle` block and do not use it. They show the idea, not the syntax. For syntax use `../building-with-swampclub/reference/lifecycles.md`.

**`@swamp/issue-lifecycle`** (official, 1,713 pulls). Swamp Club's own issue flow: triage, plan, iterate, approve, implement, driven as a local conversation with Claude, posting each lifecycle entry and status change back to the lab issue. Methods called in the wrong phase bounce and plans are never auto-approved, so the agent cannot skip a step after losing context. Read it with @stack72's write-up for why the gate belongs in the type. [registry](https://swamp-club.com/extensions/@swamp/issue-lifecycle) · [source](https://github.com/swamp-club/swamp-extensions) · [post](https://stack72.dev/the-lifecycle-of-a-swamp-issue/)

**`@mgreten/software-factory`** (858 pulls). An extended fork of the generic factory engine behind `@swamp/software-factory` and `@adam/software-factory`. Stages, transitions, gates, artifacts and prompts are definition data; the fork adds run migration after a definition change, terminal-run recovery without resetting history, approvals bound to exact artifact versions and digests, and attempt leases with heartbeats. Its description includes a capability table across the three packages. Read the author's scale-back post next to it: it is the best cautionary tale on this shape. [registry](https://swamp-club.com/extensions/@mgreten/software-factory) · [source](https://github.com/meagerfindings/mgreten-swamp-extensions) · [post](https://matgreten.dev/posts/scaling-back-the-software-factory/)

**`@webframp/github-issue-lifecycle`** (713 pulls). Drives a GitHub issue from `opened` through triage, planning (with an `iterate` feedback loop), approval, implementation and PR linkage to `done`, with a `pr_failed → pr_open` retry edge and `close` from any state. State is versioned data; labels and comments sync back through the `gh` CLI. Small enough to read in one sitting. [registry](https://swamp-club.com/extensions/@webframp/github-issue-lifecycle) · [source](https://github.com/webframp/swamp-extensions)

Full list: `projects/lifecycles-and-state-machines.md`.

Related shapes: `gates-and-approvals.md` (gates inside one run), `agents-in-workflows.md` (agents that drive a factory).
