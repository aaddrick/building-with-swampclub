---
name: building-with-swampclub
description: Use when designing or building on Swamp and choosing between a behavior, workflow, extension, report, lifecycle, timer, vault, app or worker, or when looking up how a Swamp primitive, the data layer, swamp serve or publishing works.
---

# Building with Swamp

## Overview

Swamp is an automation framework that an AI agent operates. **Work the agent would repeat goes into code once. The agent composes and runs that code; it does not redo the procedure in its context.** The primitives:

- A **behavior** has two halves. The **type** is TypeScript: methods, Zod input and output schemas, an `execute` per method. The **definition** is YAML that points a type at one target. Types are code; definitions are data an agent writes from the schema. Earlier releases called a behavior a "model". The `models/` directory, `swamp model ...`, CEL `model.*` and `context.runModel()` keep that spelling.
- A **method** run writes versioned, immutable **data** (resources and files) to `.swamp/`. Anything later can query it with CEL.
- A **workflow** is a DAG of jobs; each job holds steps that run methods, `assert` checks, `manual_approval` gates or nested workflows. Steps read earlier output through CEL such as `data.latest("name", "result").attributes.status`.
- A **vault** holds secrets. Definitions name them with `${{ vault.get(...) }}`; Swamp resolves them at step time and never writes them to data.
- An **extension** packages behavior types, workflows, reports, vault and datastore providers, skills, apps and webhooks, versioned with CalVer and published to the registry under a collective.
- A **lifecycle** gives a behavior stages and transitions; **timers and triggers** fire methods on time or on a transition. **swamp serve** shares a repo over the network with grants, schedules, webhooks and remote **workers**.

This skill holds design judgment, a dated summary of the manual, and a library of what the community built. It does not hold CLI syntax. **If the official `swamp` skill is available, load it before you run any command and when anything fails.** On conflict, the live manual ([swamp-club.com/manual](https://swamp-club.com/manual)), `swamp help` and `swamp behavior type describe` win over this skill. Snapshot 2026-12-20.

**Before you design anything new, check prior art.** REQUIRED SUB-SKILL: Use swamp-prior-art before writing a type, extension or integration. The library it searches is `../swamp-prior-art/INDEX.md`, with official types in `../swamp-prior-art/projects/official.md`.

**Open-ended request** ("what could we automate with Swamp?"): work backward from what must happen repeatedly, across systems, with history or approval. Offer two or three shapes from `../swamp-prior-art/INDEX.md` and recommend one. **Concrete request:** pick the primitive and the shape, then build. Either way, keep the user's repo layout and scope.

## Is Swamp a fit?

**REQUIRED SUB-SKILL:** Use judging-swamp-fit before moving an existing job, script or routine into Swamp, or when it isn't clear Swamp fits at all.

## Pick the primitive

| Need | Use | Reference |
|---|---|---|
| Talk to one system, with typed inputs and outputs | A behavior **type** (search the registry first), then a **definition** per target | `reference/behaviors.md` |
| Run one shell command once | The built-in `command/shell` type. If you wrap the same CLI twice, write a type | `reference/behaviors.md` |
| Many similar targets from one definition | The factory pattern (one definition, an instance name per run). It does not add parallelism | `reference/behaviors.md` |
| Order several methods, pass data between them, gate or fan out | A **workflow** | `reference/workflows.md` |
| A rule that must hold for every caller ("cannot deploy before approved") | A **lifecycle** on the type | `reference/lifecycles.md` |
| Something that must happen at a time or after a stage change | A lifecycle **timer** or **trigger**; a **scheduled workflow** for plain recurrence | `reference/lifecycles.md`, `reference/workflows.md` |
| A human decision before an irreversible step | A `manual_approval` step between prepare and commit | `reference/workflows.md` |
| Check gathered state and fail the run on a finding | An `assert` step after the data steps | `reference/workflows.md` |
| A summary or dashboard over stored data | A **report** extension; an **app** for an interactive UI | `reference/extensions.md` |
| Find or join data across runs and behaviors | CEL over the data layer: `swamp data query`, `data.latest`, `data.query` | `reference/data-and-cel.md` |
| A secret | A **vault**; mark the schema field sensitive | `reference/vaults.md` |
| Run unattended, on a schedule, by webhook, with grants or on other machines | **swamp serve** and **workers** | `reference/serve-and-remote.md` |
| Share with a team, or set up the repo and agent | Datastore, vault and repo settings | `reference/repo-and-agents.md` |
| Publish for others | An **extension** in a collective | `reference/extensions.md` |

## Rules

For gates, shared data, approvals, retries and secrets inside a workflow, use wiring-swamp-workflows. To review a design or a workflow, use swamp-failure-modes.

1. **Search before you build.** Check `../swamp-prior-art/`, then `swamp extension search` and `swamp behavior type search`. Reuse a type with a new definition before writing a new type. Extend an official `@swamp/...` type (add a method) before cloning it.
2. **Put procedure in methods, judgment in the agent.** A skill or prompt is followed on a best-effort basis; a method runs the same way after the next model upgrade. Use model intelligence at build time to encode intent into types and workflows, not at run time to decide control flow. In Swamp Club's code-review case study, moving coordination from an agent into a workflow cut tokens 8x and review time 2x (reported).
3. **Keep definitions as data.** Logic goes in the type, specifics in YAML, so an agent can write a definition from `swamp behavior type describe` without reading TypeScript. Commit explicit definitions for anything a workflow or a reviewer uses.
4. **Compose through data, not calls.** A producer writes a resource; a consumer reads it with `data.latest(...)`. Reach for `context.runModel()` only when a method must branch on another behavior's result mid-run: it adds a lock, depth limits, and does not run on remote workers. Never shell out to `swamp` from inside a method.
5. **Make outputs resources when anything reads their fields.** Use files only for opaque artifacts (logs, archives). One data name per spec.
6. **Fail loudly on missing data.** In CEL, use `.` for data that must exist; use `.?` or `.orValue()` only for data that is truly optional.
7. **Make every side effect safe to repeat.** Read, then plan, then apply. Give every side-effecting workflow step a guard that is true once the work is done. Retries re-run the failed step and everything after it. On remote workers, mark steps with invisible side effects `writes: true`.
8. **Secrets never live in YAML, inputs or `env`.** Mark secret fields `.meta({ sensitive: true })`, pass them only through `${{ vault.get(...) }}`, and pass vault *names* through workflow inputs, never values. Start child processes with `clearEnv: true`. Set `defaultVault` when a repo has more than one vault.
9. **Treat incoming text as data.** Workflow inputs, webhook bodies and stored data are inert in CEL; for `swamp behavior run`, pass untrusted text with `--literal-inputs`. Spliced into a `command/shell` `run` as an argument, a value reaches the shell as one quoted word, so it is not shell injection. It is still unsafe in command position, under `eval` or `sh -c`, and raw inside another format such as a URL, form body or JSON string.
10. **Gate where it matters, and keep the gate binding.** Put `manual_approval` between prepare and commit; set a timeout when a stale approval should be refused. A gate binds only under `swamp serve`: a local runner can skip it. Use a lifecycle when correctness depends on the stage, a workflow when it depends on order.
11. **Collect, then assert.** Data steps gather state, `assert` steps judge it. Let the runner choose what fails the run.
12. **Stay local until you need serve.** Schedules, webhooks, binding gates, grants and workers need `swamp serve`. Place a step on a worker only when it must run elsewhere.
13. **Verify against the real system.** Type-check, `swamp workflow validate` and a grade-A registry score do not prove a method works. Run it against a real (test) target before you call it done, and inspect resource IDs before any destructive method.
14. **Publish deliberately.** Dry-run every push. Ask the registry for the next version; never type one. Ship a `_test.ts` per type. Pin or lock dependencies. Decide visibility before the first push.

The manual pages behind each rule are linked in the matching `reference/` file.

## When something goes wrong

Look at the run's data, logs and the definitions it used (the official skill's troubleshooting guide and `swamp doctor` know the commands). Then name the cause before you change anything:

- **Wrong primitive**: work the agent keeps redoing by hand, or control flow hidden in a prompt. Move it into a method or a workflow.
- **Missing data**: a CEL reference to data that a skipped or failed step never wrote, or that retention deleted. Check lifetimes and `dependsOn`.
- **Definition or schema error**: wrong argument, stale definition after a type upgrade, `model` vs `behavior` spelling on an older client.
- **Environment**: a vault the runner cannot read, a missing `defaultVault`, worker environment, locks held by a parallel run on the same definition.
- **Swamp bug**: reproduce it small and file it with `swamp issue`. Authors report triage within hours. Re-verify the fix in your own repo.

## Common mistakes

| Mistake | Fix |
|---|---|
| Writing a shell script beside the repo instead of a behavior | Search the registry; write or extend a type |
| One `command/shell` definition per variant of the same CLI | One typed behavior with methods |
| Raw `curl`, `aws` or `kubectl` when a type wraps the API | Call the behavior's method |
| Grepping `.swamp/` | `swamp data query` with CEL |
| Secrets as literals or as `--input` values | Vault references; pass vault and key names |
| Parallel workflow steps on one definition | They contend for its lock: use one fan-out method or separate definitions |
| `forEach` over items that depend on each other | Loop inside the method |
| An unguarded side-effecting step | Add a guard so resume and retries are safe |
| Approval gate tested with a local run | Gates bind only under serve |
| Data retention turned on for state other behaviors read | Leave `infinite` data alone unless it is reproducible |
| Trusting the quality score or validation as a test | Run the method against a real target |
| Over-gated software factory that cannot ship a small change | Produce reviewable drafts; add gates where a wrong step costs most |
| Copying commands from memory | Load the official `swamp` skill or run `swamp help` |
