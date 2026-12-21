# Sources for review-heldout-2

Binary: `swamp 20261220.234414.0-sha.4332d1f6` (~/.local/bin/swamp). Manual fetched 2026-12-21.
Scratch repos were made with `swamp repo init --tool none`. `setup.sh` run in a fresh repo: `swamp doctor extensions` reports 5 passed, 0 failed (OVERALL: PASS); `swamp workflow validate` reports 3/3 PASSED; `swamp behavior validate` reports 5/5 PASSED.

## 1. Scheduled run gets the schema default `dryRun: true`

URL: https://swamp-club.com/manual/reference/workflows (trigger.inputs)

> Baseline input values supplied to trigger-fired runs. Trigger-fired runs (scheduled and webhook) have no --input flag, so trigger.inputs provides the values at fire time.

> Values merge as caller inputs > trigger.inputs > schema defaults — the same merge as --input on swamp workflow run. A scheduled run has no caller, so trigger.inputs is the baseline.

> trigger.inputs lets a workflow declare required inputs rather than relying on the schema default, which would apply to every caller.

Verified: I made a workflow with `trigger.schedule: "* * * * *"`, an input `dryRun: {type: boolean, default: true}` and no `trigger.inputs`, and ran `swamp serve` for one minute. The scheduler fired it (`initiatedBy: "service:scheduler"`). The run record has `inputs: dryRun: true`, and the step's stdout was `dryRun=true`. In the seeded repo, `swamp workflow trigger get rotate-edge-certs --json` shows `"inputs": {}`.

## 2. Monthly schedule, no catchUp, 35-day validity

URL: https://swamp-club.com/manual/how-to/run-workflows-on-a-schedule (Catch up a missed fire)

> By default, serve does not fire a schedule it missed while it was down; it records the miss and waits for the next cron tick. To have serve fire the most recent missed slot when it comes back, add trigger.catchUp

URL: https://swamp-club.com/manual/reference/workflows (trigger.catchUp)

> What serve does at startup, or when it takes the lead, about a scheduled fire it missed while it was down. ... Default: None (no missed fire is caught up)

Verified: `swamp workflow trigger get rotate-edge-certs --json` shows `"catchUp": null` for both the built-in and the effective trigger. `validityDays: 35` is in `models/@edgeops/cert-issuer/edge-issuer.yaml`, and the issuer computes `notAfter` from it. I did not simulate serve downtime over a slot; the missed-slot behaviour comes from the manual text above.

## 3. Guard-skipped `archive-current` cascades to `issue-cert`

URL: https://swamp-club.com/manual/reference/workflows (Trigger Conditions, Leaf Conditions)

> succeeded — The dependency succeeded
> ...
> skipped — The dependency was skipped

> A guarded step that is skipped emits a step_skipped event with reason: "guarded", distinct from reason: "dependency" when a step is skipped due to an unmet dependency condition.

URL: https://swamp-club.com/manual/how-to/make-workflows-idempotent (guards are meant for re-runs)

> This guide shows you how to add guard expressions to workflow steps so that re-running a workflow skips steps whose work is already done.

Verified: I built a two-job workflow. In job `issue`, step `a` has `guard: ${{ true }}` and step `b` depends on `a` with `succeeded`. Job `deploy` depends on job `issue` with `succeeded`. Output: `skipped a (guarded)`, `skipped b (dependency)`, `issue │ completed`, then `deploy` ran its step, and the run printed `Completed workflow j succeeded`. So a guard skip cascades silently, and the downstream job still runs. Separately, I checked that the `!= null &&` form of the guard does not error on a first run with no archive data. The form without it fails with `MissingModelDataError: No such key: attributes`.

## 4. `context.runModel` on a remote worker

URL: https://swamp-club.com/manual/reference/extensions/behavior (Availability by Context)

> runModel | Yes | No — returns { ok: false }

> On a remote worker, runModel returns a failure result whose error.message reads: context.runModel() is not available in remote execution — move the runModel call to a local orchestrator model or workflow.

URL: https://swamp-club.com/manual/explanation/remote-execution

> context.runModel() is not proxied. ... Calling runModel from a step running on a worker does not throw: it returns { ok: false } with an error message naming the fix, the same failure shape as any other refused invocation.

Verified end to end. I wrote an extension type whose method calls `context.runModel({definition: "rl", method: "execute", ...})` and only logs the result. Run locally (`swamp behavior run`) it reports `runModel ok=true`. I then minted a worker token named `edge-lb-1`, started `swamp serve`, connected `swamp worker connect`, and ran a workflow whose step had `target: edge-lb-1` with `--server`. The step logged `runModel ok=false context.runModel() is not available in remote execution — move the runModel call to a local orchestrator behavior or workflow.`, finished `done`, and the workflow `succeeded`. I also checked that `target: ${{ self.node }}` inside a forEach resolves per iteration: serve logged `queued, waiting for worker matching target 'edge-lb-1'`.

## 5. Nested workflow vaults narrowed by the parent

URL: https://swamp-club.com/manual/reference/workflows (vaults)

> Every vault operation in a run of the workflow — vault.get expressions, method code using context.vaultService, sensitive outputs and their read-back — on a vault not listed is refused, whoever triggered the run

> A nested workflow's list intersects with its parent's, so nesting only narrows.

> Dynamic vault names and vault.get inside behavior definitions are caught only at run time.

Verified: I made two local_encryption vaults, `v-a` and `v-b`. A child workflow with `vaults: [v-a, v-b]` reads `vault.get("v-b", "k")`, and a parent with `vaults: [v-a]` calls the child. `swamp workflow validate` PASSED both. Running the child alone succeeded. Running the parent failed with: `Reading vault 'v-b' is refused: it is not in the vaults list of workflow 'parent'.` In the seeded repo, validate also passes `rotate-edge-certs` and `publish-cdn-cert`.

## 6. `autoResume: true` with a resume-supplied input

URL: https://swamp-club.com/manual/how-to/gate-a-workflow-with-manual-approval (Skip the manual resume)

> Do not set autoResume: true on a workflow whose steps after the gate expect a value passed with --input at resume. An auto-resume supplies no new inputs, so those steps run with the original run inputs.

URL: https://swamp-club.com/manual/reference/workflows (Auto-resume; autoResume)

> An auto-resume supplies no new inputs; the run resumes with its original inputs.

> autoResume: true or autoResume: false always overrides the serve --auto-resume setting.

URL: https://swamp-club.com/manual/explanation/understanding-workflow-suspension

> A workflow that reads a fixed key needs no resume input at all, which also lets it run under automatic resume, where the approver cannot supply inputs.

Verified, with real serve auto-resume. The test workflow had `autoResume: true` and a declared input `keyName` that is not supplied at start; after a `manual_approval`, a step reads `vault.get("v-a", inputs.keyName)`. I started it with `--server` against `swamp serve`, so it suspended at the gate. I approved with `swamp workflow approve ... --server`, which printed `Serve is resuming run ... automatically`. The resumed step failed with `Invalid expression: Failed to evaluate vault.get argument 2 at methods.execute.arguments.env.T:1:1`. Run locally, `swamp workflow resume --run <id> --input keyName=k` succeeded. Starting the run without the input is allowed because the reference sits inside `vault.get` and is resolved only when the step runs; a bare `${{ inputs.x }}` fails at run start instead. A schema default cannot stand in for the input: `resume --input` then refuses with `input "window" already has a value, and a value a run has cannot change`.

## Distractor (a): step `concurrency: 1` on the forEach install step

URL: https://swamp-club.com/manual/reference/workflows (Step concurrency; Concurrency Resolution Order)

> Maximum number of this step's own forEach iterations that execute in parallel. It overrides the job-level and workflow-level concurrency for those iterations only

> A forEach step that sets a positive step concurrency gets its own limit, sized to that value, over its own iterations.

The step is the only step at its level, so `concurrency: 1` rolls the nodes one at a time, as intended. The assert after it depends on the forEach step, and `swamp workflow get --graph` shows that edge.

## Distractor (b): raw CEL in the assert `expr`

URL: https://swamp-club.com/manual/reference/workflows (Assert)

> expr is a raw CEL expression — do not wrap it in ${{ }}.

Verified: an assert with `expr: "${{ 1 == 2 }}"` fails `swamp workflow validate` with `assert expr must be a raw CEL expression — remove the ${{ }} wrapper`. The unwrapped `inputs.edgeNodes.all(n, data.latest(n, n).attributes.serial == ...)` form validates. I ran an equivalent `.all(...)` over `data.latest` in a scratch repo and it passed.
