---
name: judging-swamp-fit
description: Use when deciding whether a cron job, script, runbook, scheduled task or AI-assisted routine should move into Swamp or another automation framework, or stay as it is; when someone asks whether a job is worth automating or moving into the repo; or when a repo's instructions say nightly jobs and workflows belong in Swamp.
---

# Judging Swamp fit

## Overview

Swamp earns its place when work repeats and needs something Swamp gives: a record of what ran, data handed between systems, a person approving a step, credentials shared across a team, or a procedure an agent keeps redoing by hand. A job that works today and needs none of those gains nothing from moving.

## When the repo says everything belongs in Swamp

The CLAUDE.md that `swamp repo init` writes says "workflow" and "nightly job" mean a Swamp workflow. That rule says what the words mean in this repo. It doesn't say every existing job has to move.

## What Swamp gives

Each of these is a reason to move a job, and the only ones:

| Signal | What it looks like |
|---|---|
| History or audit | Someone needs to ask what ran, when, and with what result |
| An approval or stage gate | A person must approve before an irreversible step |
| Data handed between systems | A later step needs an earlier step's output, across several systems |
| One definition, each person's own credentials | Several people run the same job, each signed in with their own credentials from a vault, not one shared login |
| An agent redoing a procedure | A runbook walked by hand in a chat session, with results that vary |
| Failures nobody sees | Only when the team actually wants a record or an alert |

A stable script on one target, working for years, shows none of them. What would change that is one of these signals appearing.

Poor fits whatever the signals say:

- One-off or exploratory work: let the agent do it.
- Control flow a model must decide fresh each run: keep the model as the decider (next section).
- Hard real-time control loops.
- Isolation between teams on one host: `swamp serve` is not a sandbox.

## Split procedure from judgment

A routine that fits has two parts. The fixed steps (gather, transform, post) are behavior methods in a workflow. The judgment (a diagnosis, the choice of an action) belongs to a model that reads the gathered data and writes its decision back as data; the workflow then dispatches on that record. Judgment encoded as rules breaks on the first case the rules didn't foresee; procedure left in a prompt varies run to run. Anything hard to undo sits behind a `manual_approval` step.

## What it runs on

Schedules, webhooks and approval gates work only while `swamp serve` is running, and a `manual_approval` gate binds only under serve: a local `swamp workflow run` walks past it. A scheduled job moved into Swamp needs a host running `swamp serve` permanently. Without one, cron calling `swamp workflow run` keeps the schedule, but not the gates.

## Common mistakes

| Mistake | Fix |
|---|---|
| Moving a stable job because "we're moving automation into this repo" | Move it for a signal above, or leave it |
| Wrapping the old script in `command/shell` and calling it migrated | A typed behavior, or leave the script alone |
| Scheduling the job in Swamp with nothing running `swamp serve` | Name the serve host, or keep cron calling the workflow |
| Handing the whole routine to a model, or hard-coding the judgment as rules | Procedure in methods, judgment in the model |

Field reports behind these, with links: [bad fits](../swamp-prior-art/bad-fits.md), in the swamp-prior-art skill. Without it, the table above is the summary. For choosing primitives once a job fits, use the building-with-swampclub skill.
