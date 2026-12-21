# Shape: Agents in Workflows

Snapshot 2026-12-20. Pull counts and scores are from the registry on that date.

**Use when** a job needs model judgment at a few points and plain code everywhere else: code review and repair, PR triage, incident and alert triage, onboarding and other business processes, document drafting, research briefs, issue classification, or any agent skill whose coordination you want to make cheaper, faster and inspectable.

## The shape

```
trigger (CLI, schedule, webhook, A2A front end)
  → deterministic steps: validate inputs, gather context, compute what to ask
  → agent or LLM call as a typed method: narrow prompt in, schema-checked JSON out
  → every agent output written as versioned, typed data (findings, verdicts, cost)
  → code decides: caps, adjudication, loop exit, risk tier; never the agent's self-report
  → assert / approval gate on the recorded verdict → act or stop with a reason
```

The core move is to take the coordinator out of the agent. Bookkeeping (dispatch, retries, counting, "are we done") becomes code in a behavior method or workflow; the agent is called only where judgment is needed, and its answer is data the next step can query.

Sketch, modelled on the `run` method of `@adam/garfield` (one method holds the bounded loop; source: https://github.com/adamhjk/garfield-extension, `extensions/models/garfield.ts`). One change: garfield writes its result and then throws `Garfield blocked: <reason>`, so the step fails; the manual endorses that write-then-throw pattern (https://swamp-club.com/manual/explanation/behaviors-types-and-methods). The sketch returns normally and lets an `assert` step fail the run, so the verdict shows as a severity-tagged assert result. Placeholders are in `<angle brackets>`. Syntax follows `../building-with-swampclub/reference/behaviors.md`.

```ts
// extensions/behaviors/review_loop.ts   (trimmed sketch, not a drop-in)
import { z } from "npm:zod@4";

const Finding = z.object({ severity: z.enum(["blocker", "high", "medium"]), path: z.string(), concern: z.string(), fix: z.string() });
const Checkpoint = z.object({ workItem: z.string(), snapshotHash: z.string(), reviewCalls: z.number(), actorCalls: z.number(), findings: z.array(Finding) });
const Result = z.object({ workItem: z.string(), status: z.enum(["passed", "blocked"]), reason: z.string(), reviewCalls: z.number(), actorCalls: z.number() });

export const behavior = {
  type: "@<collective>/review-loop",
  version: "2026.12.20.1",
  resources: {
    checkpoint: { description: "Phase and accounting per work item", schema: Checkpoint, lifetime: "infinite" as const, garbageCollection: 20 },
    result: { description: "Terminal verdict per work item", schema: Result, lifetime: "infinite" as const, garbageCollection: 10 },
  },
  methods: {
    run: {
      description: "Validate, review, repair and re-review under fixed caps",
      arguments: z.object({
        workItem: z.string(), workspaceDir: z.string(),
        maxActorCalls: z.number().int().min(0).max(2).default(2),     // garfield's own bounds
        maxReviewCalls: z.number().int().min(1).max(20).default(16),
      }),
      // deno-lint-ignore no-explicit-any
      async execute(args: any, context: any) {
        const snap = await <hashWorkspace>(args.workspaceDir);         // resume only on the same tree
        const prior = await context.readResource(`checkpoint-${args.workItem}`);
        // ... restore counters from `prior` when prior.snapshotHash === snap
        // Each agent call: `codex exec --json --output-schema <file> -` via Deno.Command,
        // stdin = narrow prompt, then Finding.array().parse(output). Garfield does exactly this.
        // After every call: context.writeResource("checkpoint", `checkpoint-${args.workItem}`, {...})
        // Exit in code: findings left after maxActorCalls → status "blocked", reason
        // "findings_remain_after_actor_limit" (fail closed), never "passed".
        // Sanitize workItem before using it in a name: garfield's resourceKey() is a slug plus an FNV hash.
        const handle = await context.writeResource("result", `result-${args.workItem}`, {
          workItem: args.workItem, status: "<passed|blocked>", reason: "<reason>", reviewCalls: 0, actorCalls: 0,
        });
        return { dataHandles: [handle] };
      },
    },
  },
};
```

```yaml
# workflow: one step runs the loop, an assert judges the recorded verdict
jobs:
  - name: review
    concurrency: 1
    steps:
      - name: run
        task:
          type: behavior
          behaviorType: "@<collective>/review-loop"
          behaviorName: review-loop
          methodName: run
          inputs: { workItem: "${{ inputs.workItem }}", workspaceDir: "${{ inputs.workspaceDir }}" }
      - name: verdict
        dependsOn: [{ step: run, condition: { type: succeeded } }]
        task:
          type: assert
          expr: data.latest("review-loop", "result-" + inputs.workItem).attributes.status == "passed"
          message: "Review loop did not pass"
          severity: high
```

## Variants

- **Skill-to-workflow translation (the case study)**: read the skill, have the agent explain it with diagrams, then ask it to "translate the behavior of the skill as directly as possible into deterministic code within Swamp behaviors and workflows". Add a risk phase that scales review effort to the change. Build a black-box benchmark that runs both. `@adam/garfield`.
- **Agent front end, Swamp back end**: a chat agent collects the request; Swamp workflows do the work in every system; manual tasks and approvals go to the owning department. Gemini Enterprise over A2A, Asana for status (enterprise onboarding case study).
- **Software factory**: a work item moves through stages; coding agents run inside stages; gates check evidence before a move. `@swamp/software-factory`, `@adam/software-factory`, `@mgreten/software-factory`, `@magistr/swamp-go-brr`, `@puddleworks/puddleworks-factory`. The state machine side is in `lifecycles-and-state-machines.md`.
- **Coding-agent invoker**: one type runs any agent CLI (claude, codex, opencode, amp, gemini, pi, as the extensions list them) with typed inputs and records tokens, cost, duration, retries and exit code. Other behaviors call it instead of shelling out themselves. `@mgreten/cli-agent`, `@funsaized/cli-agent`, `@swamp/agent-runner`, `@maphew/agent-task` ("one authority on how a headless agent is launched").
- **Review panel**: several reviewer personas or lenses run in isolated sessions over one change; code merges findings into one contract. Lenses ship as skills (`@atalanta/ts-review-lenses`, `@kneel/eda-review-lenses`); the reviewer is a separate cli-agent instance (`@atalanta/external-reviewer`); a deterministic linter can emit the same findings contract (`@atalanta/vale-review`). `@mgreten/code-review-panel`, `@mgreten/code-review-rubric`, `@webframp/gitlab-review` (human gate before posting).
- **Cheap screen before an expensive model**: a decision model scores each item, a workflow compares to a threshold, the frontier model sees only what passes. Swamp Club alert triage on `@webframp/typesafe-batch`; `@keeb/rote-classifier` (rubric plus fail-closed gate).
- **One tool-less LLM call**: the model only extracts or classifies; deterministic code picks and acts; output is schema-validated and sanitized. `@adam/trip-planner`, Adam Jacob's lethal-trifecta rebuild.
- **Route prompts away from the model**: a recipe maps a phrasing to one method call; only what no recipe matches reaches Claude. `@puddleworks/recipes`, `@puddleworks/puddlerouter`.
- **Agent-guided framework**: the agent interviews a human and writes each answer as versioned data; the behavior holds the method, the agent drives it. `@webframp/ddd-guidance`, `@webframp/threat-model`, `@webframp/rice-scoring`.
- **Narrow, allowlisted tools for unattended agents**: fixed log names, redaction, deny-by-default egress, path guards. `@sntxrr/log-tail`, `@skunk-ape/web-brief`, `@mgreten/brief-sanitize`, `@mgreten/contained-git-write`.
- **Record every agent turn**: commands, file fingerprints and cost as data, with no model call. `@vcjdeboer/session-agent`, `@swamp/agent-sessions`, `@twonines/agent-session-handoff`.
- **Single LLM content method**: one method per content kind (post, page, image). Not coordination; just a typed call. `@alvagante/content-*`, `@dougschaefer/openai-document`.

## Field lessons

- Take the coordinator out of the agent. Swamp team, code review case study: about 4.5M to about 500K tokens (8x), about 12 to about 6.5 minutes (2x), 23 to 3 agents; on the harder `payment-idempotency` case 12.3M to 1.57M tokens (7.8x) and 30.2 to 10.5 minutes, with both treatments failing that case (reported). "Most of the savings came from removing the coordinator agent." [case study](https://swamp-club.com/case-studies/code-review-token-reduction), [benchmark](https://github.com/adamhjk/garfield-extension/tree/main/benchmarking).
- Quote the case-study table row you mean, not a headline. The case study gives 2x on the representative case and almost 3x on the hard one; the behavior paper rounds to 3x; the press release's "up to 6X speed" is a general claim, not a code-review figure. [case study](https://swamp-club.com/case-studies/code-review-token-reduction), [behavior paper](https://swamp-club.com/behavior), [press](https://swamp-club.com/press/swamp-ushers-in-the-second-ai-frontier).
- Store each sub-agent's output as typed, versioned data. Every step is inspectable afterward, and a reviewer can see its own earlier work, which avoids repeated rework. Case study, as above.
- Make the loop fail closed. The skill declared success with defects left; the workflow reported "findings remain" at the actor limit. @adam, [token spend guide](https://www.adamhjk.com/blog/a-practical-guide-to-reducing-token-spend/); echoed by @mellens.
- Validate every input up front with behaviors, so an incomplete request becomes a prompt for more data instead of rework. Enterprise media company: 60% less onboarding time, 2 weeks from scoping to proof of value, most of it requirements (reported). [case study](https://swamp-club.com/case-studies/enterprise-media-onboarding).
- Reverse-engineer the systems you orchestrate (ServiceNow in the onboarding case) so the agent never improvises against them. Same case study.
- Use frontier models at build time to encode intent into behaviors, not at run time to decide control flow. Trip planner: 24,611 vs 1,183 input tokens, about 14x fewer, single unoptimized example (reported). [behavior paper](https://swamp-club.com/behavior), [swamp-trip-planner](https://github.com/adamhjk/swamp-trip-planner).
- Screen with a cheap decision model before a frontier model. Watson Labs on Swamp Club's alert triage: one Claude triage costs about as much as 1,365 screens; headline "91% cheaper, 14.8% faster" (title claim; no method given). [blog](https://blog.watson-labs.co.uk/typesafe-ai-alert-fatigue/).
- Ask a decision model a narrow question with a probability out. It can be confidently wrong when the question is wrong (98% on the wrong question, 1,252 calls, reported). @vcjdeboer, [jev-reliability](https://vcjdeboer.github.io/jev-reliability/). Unrelated background let a wrong answer through at 0.97 in an 84-case comparison (reported). @mgreten, [post](https://matgreten.dev/posts/openai-decisions-vs-jev/).
- Agentic review converges early, then oscillates: 65% merge-ready after one round, a plateau near 87%, 29% shipped on warn; count rounds including warn-shipped issues or cost is understated by 44% (372 issues, 11,967 verdicts, reported). Cap the rounds. Watson Labs, [blog](https://blog.watson-labs.co.uk/6-learnings-from-12000-agentic-code-reviews/).
- Prefer separate workflow steps chained by data (`../building-with-swampclub/reference/behaviors.md`). When a method must call another behavior mid-run, use `context.runModel()`, not a nested `swamp` shell-out, so a child LLM call never fires twice. @mgreten, [swamp fables](https://matgreten.dev/posts/swamp-fables/). `runModel` is unavailable on remote workers (`../building-with-swampclub/reference/behaviors.md`).
- Persist provider, timing, usage and test counts per agent step; a 401 is an auth failure, not a model failure, and must not use up an attempt. @mgreten, [post](https://matgreten.dev/posts/some-bots-just-want-to-watch-the-token-burn/).
- Eleven FAILs from a cross-model reviewer on a datastore plan were a signal that the plan had no clear purpose: "I didn't stop to think what does it get me." Treat repeated rejection as a reason to revisit the goal, not only to cap rounds. @jpisgeek, [post](https://blog.slogd.net/posts/eleven-fails-and-a-robot/).
- A personal agent with tools, private data and outbound messages hit the lethal trifecta; the rebuild was 8 behaviors with one tool-less LLM call, schema validation and deterministic sanitization. @adam, [post](https://www.adamhjk.com/blog/avoiding-the-lethal-trifecta-with-swamp/).
- Without a workflow an agent checked three alarms, declared health and skipped the metric that held the spike. A workflow that pulls the metrics every run stopped the misses. @webframp, [seven months](https://webframp.com/posts/seven-months-with-swamp/).

## Flagships

**`@adam/garfield`** (47 pulls). The code review case study in code. One workflow step calls one `run` method that holds the whole bounded loop: validate, review with up to `maxConcurrentReviewers` reviewers, repair with at most `maxActorCalls` actor calls, re-validate, re-review independently. Each agent call is `codex exec --json --output-schema`, parsed against a zod schema. A `checkpoint` resource keyed by a workspace snapshot hash lets a run resume, and a `result` resource records the verdict and full agent accounting. Exits such as `findings_remain_after_actor_limit` and `repeated_finding_without_progress` end as `blocked`, not passed. Read it for the shape of a fail-closed agent loop, and read the benchmark suite for how to prove a translation. [registry](https://swamp-club.com/extensions/@adam/garfield) · [source](https://github.com/adamhjk/garfield-extension) · [case study](https://swamp-club.com/case-studies/code-review-token-reduction)

**Enterprise onboarding (case study, no public source)**. A media company onboards contractors across HR, technology, legal and hiring managers. A Swamp-built agent sits behind Google Gemini Enterprise over the Agent-2-Agent protocol; a wizard collects every field; behaviors validate the request so incomplete ones go back as prompts; workflows fill ServiceNow and the other systems; Asana shows each step, and manual approvals go to the owning department. Reported: 60% less onboarding time, 2 weeks to proof of value. Read it as the pattern for an agent front end over a deterministic back end. [case study](https://swamp-club.com/case-studies/enterprise-media-onboarding)

**`@mgreten/cli-agent`** (1,174 pulls). Invokes claude, opencode, amp, gemini, codex, grok or pi with typed inputs (its list; Google is sunsetting Gemini CLI for Antigravity CLI, [Google](https://developers.googleblog.com/an-important-update-transitioning-gemini-cli-to-antigravity-cli/)) and records tokens, cost, duration, retries and exit code. Other extensions delegate their LLM call to it (`@mgreten/code-review-rubric`, `@mgreten/pr-browser-test-planner`), and `@atalanta/external-reviewer` composes any instance of it as an independent reviewer. Read it for the "one invoker, many callers" layout. [registry](https://swamp-club.com/extensions/@mgreten/cli-agent) · [source](https://github.com/meagerfindings/swamp-cli-agent)

Full list: `projects/agents-in-workflows.md`.

Related shapes: `gates-and-approvals.md` (the gate on the agent's verdict), `lifecycles-and-state-machines.md` (factories as state machines).
