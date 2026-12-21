# Reference: Workflows

Workflow YAML, the execution model, approval gates, recovery, schedules and the workflow CLI, distilled for an agent that writes and runs workflows.

Snapshot 2026-12-20. The live manual wins on conflict: https://swamp-club.com/manual/reference/workflows

## Contents

1. File and top-level fields
2. Jobs
3. Steps
4. Step task types
5. When expressions and targets resolve
6. forEach
7. Dependencies, conditions, `allowFailure`
8. Execution order and concurrency
9. Inputs
10. Manual approval: suspend, approve, resume
11. Failure, retry, recovery, continuation
12. Idempotency with guards
13. Cancelling and stuck runs
14. Schedules
15. Webhook triggers
16. `vaults`, `garbageCollection`, `autoContinue`
17. Guidance for agents
18. CLI
19. Validation
20. Common mistakes

---

## 1. File and top-level fields

Workflows live in `workflows/workflow-{uuid}.yaml`. Create one with `swamp workflow create <name>`; it scaffolds a `model_method` placeholder step. https://swamp-club.com/manual/how-to/core-operations/create-and-run-a-workflow

```yaml
id: d14de37a-b931-4363-97e9-fe9ec9637b60
name: deploy-pipeline
description: A multi-stage deployment pipeline
trigger:
  schedule: "0 3 * * *"
tags:
  team: platform
inputs:
  type: object
  properties:
    region: { type: string, default: us-east-1 }
  required: [region]
jobs:
  - name: build
    steps:
      - name: compile
        task: { type: behavior, behavior: builder, methodName: run }
version: 1
garbageCollection: 14d
```

| Field | Type | Notes |
|---|---|---|
| `id` | UUID v4 | Required. Auto-generated on create. |
| `name` | string | Required, unique in repo. No `..`, `\`, null. `/` only in scoped names like `@team/deploy-pipeline`. |
| `description` | string | For people. |
| `guidance` | `{description, body}` | For agents. See section 17. |
| `trigger` | object | `schedule`, `timezone`, `inputs`, `catchUp`, `jitter`. See section 14. |
| `tags` | `Record<string,string>` | Values must be strings. |
| `inputs` | JSON Schema (`InputsSchema`) | Read as `inputs.*` in step expressions. |
| `jobs` | `Job[]` | Required, at least 1. |
| `version` | positive int | Default `1`. |
| `concurrency` | non-negative int | Parallel jobs per dependency level. `0`/unset = unbounded. |
| `target` / `labels` / `platform` / `queueTimeout` | placement | Inherited by jobs and steps. `target` and `labels` are mutually exclusive. https://swamp-club.com/manual/reference/remote-execution/workflow-placement |
| `affinity` | bool | Pin all placed steps to one worker. No-op without placement (warning). |
| `autoResume` | bool | Serve resumes after the last gate is approved through serve. Section 10. |
| `autoContinue` | bool, default `true` | Serve continues runs a crash or restart cut off. Section 11. |
| `reports` | `{require, skip}` | Same format as behavior definition reports. A required report that fails fails the run. |
| `vaults` | string[] | Max set of vaults any run may touch. Section 16. |
| `garbageCollection` | duration | Run retention for this workflow. Section 16. |

Unknown keys are rejected at validate and load time, with a did-you-mean hint. Run `swamp doctor workflows` to find old files that now fail. https://swamp-club.com/manual/reference/workflows#validation

## 2. Jobs

A job groups steps. Jobs with no dependency on each other run in parallel. Use jobs for logically distinct phases (provision, test, deploy); use steps for operations inside a phase. Jobs carry their own concurrency, so a heavy phase can be throttled apart from a light one. https://swamp-club.com/manual/explanation/the-workflow-execution-model#jobs-and-steps

| Field | Notes |
|---|---|
| `name` | Required, unique in the workflow. Printable chars, space is the only whitespace allowed. |
| `description` | Shown under the job on the dashboard run page. |
| `steps` | Required, at least 1. |
| `dependsOn` | `[{ job: <name>, condition: {...} }]`. Default `[]`. |
| `weight` | Number, default `0`. Lower runs first at the same level; ties sort by name. |
| `concurrency` | Caps steps without their own limit. Explicit `0` = unbounded and does not fall back to the workflow value. |
| placement fields, `affinity` | Override workflow values. `labels: {}` clears inherited labels (steps run locally). `affinity: false` opts out. |
| `fanOut` | `"all"` or object. Run the job once per matching worker. Job-level only, not inherited, needs `labels` or `platform` and no `target`, runs only through `swamp serve`. https://swamp-club.com/manual/reference/remote-execution/fan-out |

## 3. Steps

```yaml
steps:
  - name: deploy-env
    description: Deploy to environment
    task: { type: behavior, behavior: deployer, methodName: apply }
    forEach: { item: env, in: "${{ inputs.environments }}" }
    dependsOn:
      - step: compile
        condition: { type: succeeded }
    guard: "${{ data.latest('deployer', 'result') }}"
    dataOutputOverrides:
      - specName: result
        lifetime: 30d
        garbageCollection: 5
        tags: { stage: deploy }
        vary: [environment]
    allowFailure: false
```

| Field | Notes |
|---|---|
| `name` | Unique in the job. May hold `${{ }}` under `forEach` to make unique iteration names. |
| `task` | Required. Section 4. |
| `forEach` | `{ item, in }`. Section 6. |
| `dependsOn` | Steps in the same job only. Section 7. |
| `weight` | As for jobs. |
| `guard` | CEL in `${{ }}`. Truthy skips the step. Section 12. |
| `allowFailure` | Failure does not fail the job. `succeeded` dependents do not run; `completed`/`always` do. |
| `concurrency` | Limits this step's own `forEach` iterations only. No effect without `forEach`. |
| `dataOutputOverrides` | Per-spec `lifetime`, `garbageCollection`, `tags`, `vaultName`, `vary`. See `reference/data-and-cel.md`. |
| placement fields | Step-level `target`, `labels`, `platform`, `queueTimeout`. |
| `placement` | `inherit` (default) or `own`, only on a `workflow` step. `own` cannot sit beside `target`/`labels`/`platform`. |

## 4. Step task types

The reference documents four task types. `swamp workflow get --graph` labels them `model` (behavior), `workflow`, `approval`, `assert`; it also lists a `signal` label that the reference page does not document. https://swamp-club.com/manual/reference/workflows#step-task

### 4.1 `behavior` (stored as `model_method`)

Two mutually exclusive variants.

```yaml
# Existing definition by name or UUID
task:
  type: behavior
  behavior: deployer
  methodName: apply
  inputs:
    target: "${{ inputs.region }}"
```

```yaml
# Type directly; auto-creates .swamp/auto-definitions/<name> if missing
task:
  type: behavior
  behaviorType: "@swamp/aws/ec2/vpc"
  behaviorName: my-vpc
  methodName: create
  inputs: { region: us-east-1, cidr: "10.0.0.0/16" }
```

| Field | Variant | Notes |
|---|---|---|
| `behavior` | definition | Name or UUID. |
| `behaviorType` + `behaviorName` | type | Both required together. |
| `methodName` | both | Required. Resolves at run start always. |
| `inputs` | both | Record (values may be `${{ }}`) or one `${{ }}` expression that evaluates to a map. |
| `globalArgs` | type variant only | Same two forms. Without it, `inputs` keys are split between global and method args by schema; method args win on ambiguous keys. |

Validation refuses: both `behavior` and `behaviorType`; `behaviorType` without `behaviorName`; neither; `globalArgs` with the `behavior` variant. A `type: behavior` task that also sets `modelIdOrName`, `modelType` or `modelName` is refused.

Compatibility mapping (what `workflow get` and run records show): `type: behavior` = `type: model_method`, `behavior` = `modelIdOrName`, `behaviorType` = `modelType`, `behaviorName` = `modelName`. Both spellings run.

An evaluated `behaviorName` must still be lowercase letters, digits, `-` or `_`. Carry a name beside any value that would break it (an IP address):

```yaml
- name: scan-${{ self.host.name }}
  forEach: { item: host, in: "${{ inputs.hosts }}" }
  task:
    type: behavior
    behaviorType: "@swamp/cve/dirtyfrag"
    behaviorName: dirtyfrag-${{ self.host.name }}
    methodName: scan
    globalArgs:
      targetHost: ${{ self.host.address }}
```

### 4.2 `workflow` (nested)

```yaml
task:
  type: workflow
  workflowIdOrName: notification-workflow
  inputs:
    channel: "#deployments"
```

- Max nesting depth 10. Cycles are rejected.
- The child is its own run, with its own run id and history entry.
- The step's `outputs` are the child's outputs, keyed by child step name: `steps.<parent-step>.outputs.<child-step>.<field>`. Only succeeded behavior steps of the child contribute; grandchildren are not followed. https://swamp-club.com/manual/reference/cel-expressions#steps
- Input keys are checked against the child's schema at validate and at run. Pass objects as YAML under the input's own name. Never `name:json` here; that suffix is parsed only on the command line.

| Key passed to child | `validate` | At run |
|---|---|---|
| `name:json` where `name` is declared | Fails | Step fails before child starts |
| Undeclared, child has `additionalProperties: false` | Fails | Step fails |
| Undeclared, `additionalProperties` unset | Warns | Child receives it |

- The child inherits the step's placement and worker pin unless the step sets `placement: own` or the child places itself.
- A child `vaults` list intersects with the parent's: nesting only narrows.

### 4.3 `manual_approval`

```yaml
task:
  type: manual_approval
  prompt: "Staging verified. Approve production rollout?"
  timeout: 3600
```

| Field | Notes |
|---|---|
| `prompt` | Required, non-empty. Shown to the approver. |
| `timeout` | Seconds, > 0. After it, approval fails with `Approval timed out` and the gate drops out of `swamp workflow approvals`. Omitted = waits forever. |

Section 10 has the full lifecycle.

### 4.4 `assert`

```yaml
task:
  type: assert
  expr: data.latest("server-check", "result").attributes.exitCode == 0
  message: "Server exited cleanly"
  severity: high
```

| Field | Notes |
|---|---|
| `expr` | Raw CEL. Do not wrap in `${{ }}`. Truthy = passed. Context: `data`, `inputs`, `self`, `model`, `env`, `vault`, `file`, incl. `model.method()`. |
| `message` | Required. Supports `${{ }}` interpolation. A failing interpolation is left as text. |
| `severity` | `low`, `medium`, `high`. Default `high`. |

`--fail-on` on `swamp workflow run` (default `low`) fails the run only for failures at or above the threshold:

| severity | `--fail-on low` | `--fail-on medium` | `--fail-on high` |
|---|---|---|---|
| low | fails | recorded | recorded |
| medium | fails | fails | recorded |
| high | fails | fails | fails |

- A failed assert is an allowed failure if `allowFailure: true` or its severity is below `--fail-on`.
- Each assert writes `assertResult {passed, expr, message, severity}` on its step record, visible in `--json` and `swamp workflow history get --json`.
- `--junit` emits JUnit XML (one `<testcase>` per assert); `--out <file>` requires `--junit`; `--junit` and `--json` cannot combine. `--fail-on` is not supported with `--server`.
- Use a `>-` block scalar when `expr` holds double quotes.

Pattern: collect-then-assert. A data step gathers live state, assert steps judge it. This keeps the workflow author in control of what counts as failure and how bad it is. https://swamp-club.com/manual/explanation/the-workflow-execution-model#assert-steps-and-the-collect-then-assert-pattern, https://swamp-club.com/manual/how-to/verify-infrastructure-with-assert-steps

## 5. When expressions and targets resolve

Most `${{ }}` expressions are evaluated eagerly, before any step runs. Data functions (`data.query()`, `data.findByTag()`, `data.latest()`, `data.version()`, `data.listVersions()`, `data.findBySpec()`) inside a step's `task.inputs` or task target are deferred: resolved when that step runs, after upstream steps wrote their data. https://swamp-club.com/manual/explanation/the-workflow-execution-model#data-flow-through-workflows

The task target (`behavior`, `behaviorName`, `workflowIdOrName`) resolves at run start, except when its expression reads `data.*` or `steps.*`, or the step has a `guard`. Then it resolves when the step runs. A guard-skipped step never resolves its target. `methodName` and `behaviorType` always resolve at run start. https://swamp-club.com/manual/reference/workflows#when-the-target-resolves

```yaml
- name: dispatch
  dependsOn: [{ step: decide, condition: { type: succeeded } }]
  task:
    type: workflow
    workflowIdOrName: ${{ data.latest("driver", "next").attributes.workflow }}
```

Two ways to read an earlier step's output:

| Form | Notes |
|---|---|
| `data.latest("<behavior>", "<dataName>").attributes.<f>` | Reads the data layer. Works across runs. |
| `steps.<step>.outputs.<f>` | Flat merge of the step's JSON resources; later write wins on a name clash. Only `status` and `outputs` exist. Resolves when its step runs. On resume and in history, read back from the datastore, so ephemeral or GC'd data yields no outputs. |

A step that writes a JSON resource too large to load still succeeds with a `swamp·data·resource-size` warning; the reader of its outputs fails with `ResourceTooLargeToLoadError`. Have the producer also write a small summary resource and read that. https://swamp-club.com/manual/reference/cel-expressions#resources-too-large-to-load

## 6. forEach

```yaml
forEach:
  item: env
  in: "${{ inputs.environments }}"
```

- List: `self.<item>` is each element. Map: `self.<item>` is `{key, value}`.
- `self._index` is the zero-based position (map entries in key order). Convert before concatenating: `string(self._index) + "-" + self.file`.
- `self.<item>` resolves in `behavior`, `methodName`, step `name` and `inputs`.
- Without `${{ }}` in the name, the value or index is appended: `deploy-env-staging`.
- Expanded steps inherit the template's dependencies. The guard is evaluated per iteration.
- For a definition per iteration even when items repeat, build `behaviorName` from `run.id` and `self._index`:

```yaml
- name: process-${{ self._index }}
  forEach: { item: path, in: "${{ inputs.files }}" }
  task:
    type: behavior
    behaviorType: command/shell
    behaviorName: processor-${{ run.id }}-${{ self._index }}
    methodName: execute
    globalArgs:
      run: "wc -l ${{ self.path }}"
```

Use `forEach` only for independent iterations. The engine then tracks each iteration's status and logs. If iteration B needs iteration A's result, put the loop inside the behavior. https://swamp-club.com/manual/explanation/the-workflow-execution-model#foreach-iteration

Pass a whole record per item with the expression form: `inputs: "${{ self.task.inputs }}"`, `globalArgs: "${{ self.task.globalArgs }}"`.

## 7. Dependencies, conditions, `allowFailure`

Leaf conditions: `always`, `succeeded`, `failed`, `completed` (succeeded or failed), `skipped`. Composites `and`/`or` need at least 2 children; `not` wraps one. They nest.

```yaml
condition:
  type: and
  conditions:
    - type: succeeded
    - type: not
      condition: { type: skipped }
```

Declarative error handling: an alert step on `failed`, a cleanup step on `completed`. Do not hide try/catch logic in methods. https://swamp-club.com/manual/explanation/the-workflow-execution-model#dependency-resolution-and-trigger-conditions

Skips are tagged: `step_skipped` with `reason: "guarded"` or `reason: "dependency"`.

## 8. Execution order and concurrency

- Topological sort (Kahn) by dependency level, then `weight`, then name. Same-level nodes with no mutual dependency run in parallel. Cycles fail validation with the path, e.g. `job-a -> job-b -> job-a`.
- Per level: a `forEach` step with positive step `concurrency` gets its own limit; all other steps share the job limit, else the workflow limit, else unbounded.
- Workflow `concurrency` applies across jobs at the same level.
- `SWAMP_MAX_CONCURRENT_STEPS=<n>` is a host-wide ceiling over every step and iteration of a level.

https://swamp-club.com/manual/reference/workflows#concurrency-resolution-order

`swamp workflow run` blocks until `succeeded`, `failed`, `cancelled`, or suspension at a gate. Exit code `0` only on success. No detached CLI mode; under `swamp serve` HA mode detaches runs automatically. https://swamp-club.com/manual/explanation/the-workflow-execution-model#blocking-execution

## 9. Inputs

- Set with `--input key=value` (repeatable), `--input 'key:json={"port":8080}'`, `--input-file <yaml>`, `--stdin`. A command-line value beats the same key in `--input-file`.
- `:json` is parsed only on the command line. In `--input-file` or a step's `inputs`, write YAML under the plain name; `args:json` is refused when `args` is declared (needs `v20261127.221724.0-sha.5dcc2ad6`+).
- Input values are inert: a `${{ }}` inside a passed value stays literal and logs a warning.
- Values are persisted in the run record, the history index, child run records, evaluated definitions and data of behaviors that record their arguments (e.g. `command/shell` `command`). Input schemas have no `sensitive` property (`sensitive: true` has no effect).
- Never pass a secret as an input. Pass the vault name and key, resolve in the step:

```yaml
inputs:
  properties:
    vaultName: { type: string }
    secretKey: { type: string }
jobs:
  - name: deploy
    steps:
      - name: call-api
        task:
          type: behavior
          behavior: api-client
          methodName: invoke
          inputs:
            apiKey: ${{ vault.get(inputs.vaultName, inputs.secretKey) }}
```

`${{ env.* }}` is substituted as plain text and not redacted. Use it for a vault or key name, not a secret. https://swamp-club.com/manual/reference/workflows#input-values-are-inert-and-recorded

## 10. Manual approval: suspend, approve, resume

Place the gate between the work that prepares a change and the work that commits it; make the commit step `dependsOn` the gate with `succeeded`. https://swamp-club.com/manual/how-to/gate-a-workflow-with-manual-approval

| Status | On | Meaning |
|---|---|---|
| `suspended` | run | Paused at a gate. Record persisted under `.swamp/workflow-runs/`; no process stays alive. |
| `waiting_approval` | step | Gate awaiting a decision. |
| `interrupted` | run | Cut off (crash, force exit, serve restart). |
| `unknown` | step | Outcome unknown: cut off mid-step. |
| `cancelled` | run, step | Cancelled. Terminal. |

Commands:

```bash
swamp workflow approvals                                    # gates still inside their window
swamp workflow approve gated-deploy production-gate --reason "Staging metrics nominal"
swamp workflow reject  gated-deploy production-gate --reason "Error budget exhausted"
swamp workflow resume  gated-deploy [--run <id>]
swamp workflow approve gated-deploy production-gate --run <id> --resume   # approve + resume
```

- Approve records an `approvalDecision {approved, reason, decidedBy, decidedByUsername, decidedAt}`. It runs nothing. Resume runs the rest, skipping completed steps.
- Reject marks the run `failed`. `approvalRejected: true` distinguishes it; history shows `failed (rejected)`. Filter real failures with `--filter 'status == "failed" && !approvalRejected'`.
- Resume before approving fails: `Error: Step "production-gate" is still awaiting approval. Run "swamp workflow approve gated-deploy production-gate" first.`
- `approve --resume` resumes only when no gate is left (`allGatesDecided`); otherwise it approves, exits 0, and prints `Not resumed: run <id> still waits on gate-b (approval)`. It takes no resume inputs.
- `approve`/`reject` check the `approve` action, not `run`. By default `run` implies `approve`; deny `approve` on runners for separation of duties. https://swamp-club.com/manual/reference/swamp-serve/authorization#run-implies-approve
- `swamp workflow run search --json` marks `awaitingResume: true` and `workflowHasInputs: true`.

Resume inputs: `--input`, `--input-file`, `--stdin` (the last two exclusive). They deep-merge over the original inputs; the resume value wins. The record lists the key names in `resumeInputs`, and the values are persisted like any input. `--timeout` takes seconds or `30s`/`5m`/`1h`; omitted = unbounded.

Secret minted at the gate: store it in a vault while suspended, pass only the key name.

```bash
swamp vault put deploy-secrets gated-deploy-auth-7ffa1968
swamp workflow resume gated-deploy --input authKeyName=gated-deploy-auth-7ffa1968
swamp vault delete deploy-secrets gated-deploy-auth-7ffa1968 --force
```

The step reads `${{ vault.get(deploy-secrets, inputs.authKeyName) }}`. In a `command/shell` `run`, leave the `vault.get` unquoted. A fixed key (`vault.get(deploy-secrets, auth-key)`) needs no resume input, so it works with dashboard resume and auto-resume.

### Auto-resume

Serve resumes the run itself only when an approval made through serve (dashboard or `approve --server`) decides the last gate. A local `swamp workflow approve` never triggers it.

| `autoResume` | Workflow declares inputs | serve `--auto-resume` | Auto-resumes |
|---|---|---|---|
| `true` | either | either | yes |
| `false` | either | either | no |
| unset | no | on | yes |
| unset | no | off (default) | no |
| unset | yes | either | no |

Auto-resume supplies no new inputs. Do not set `autoResume: true` when post-gate steps expect a resume `--input`. Audited as `workflow.auto_resume` / `workflow.auto_resume_failed`. https://swamp-club.com/manual/reference/workflows#auto-resume

### Gate in a nested workflow

The parent suspends on the `workflow` step. Settle the child under its own name and run id, then resume the parent:

```bash
swamp workflow approve child release-gate --run <child-run>
swamp workflow resume child --run <child-run>
swamp workflow resume parent --run <parent-run>
```

Resuming the parent first is refused and names the commands. Cancelling or rejecting the parent leaves the child suspended; the output prints the cancel command for it. Under serve the parent resumes itself when the child finishes, if the parent's auto-resume applies and the approver holds `approve` on the parent.

Why suspension is a record, not a blocked process: approvals may take days; a laptop sleeps, a runner is reclaimed. Approve and resume are separate so decision and execution can be made by different people at different times. https://swamp-club.com/manual/explanation/understanding-workflow-suspension

## 11. Failure, retry, recovery, continuation

| Situation | Command |
|---|---|
| Run `failed`; retry failed steps | `swamp workflow resume <wf> --run <id>` (printed on failure, `--run` required) |
| Re-enter a failed run at a chosen step | `swamp workflow resume <wf> --from <template-step-name>` |
| Run `interrupted` | `swamp workflow recover <wf> [--run <id>]` then `swamp workflow resume <wf>` |
| Unguarded `unknown` step | add `--acknowledge-unknown` to `recover` |
| Run left `running`, owner gone | `swamp workflow recover <wf> --run <id>`, or `swamp run doctor --fix` for all on this host |

Retry (`--run`) resets each failed step not allowed by `allowFailure`, every iteration of a failed `forEach` step, and every downstream step (in-job and through job `dependsOn`). Reset steps lose outputs; guards still decide. Refused when: a failed step is a rejected gate (use `--from <gate>`); a step is `pending`/`running`/`waiting_approval`/`unknown`; a job failed before any step; a failed step was renamed, removed or moved; a step name is used in two jobs. A retry is not exactly-once: steps downstream of the failure run again, including cleanup, and the current definitions are used. https://swamp-club.com/manual/reference/workflows#retry-failed-steps

`--from` takes the template name as written in YAML, before `forEach` expansion: `swamp workflow resume provision-stack --from 'deploy-${{ self.env }}'`. Completed steps do not re-run; each re-expanded iteration's guard decides.

Force exit (second Ctrl+C, SIGKILL) leaves the run `running`. Resume refuses with:

```
Error: No suspended runs found for workflow "slow". The latest run (faebb8ba-...) is recorded as running, but its owning process is gone. Recover it with 'swamp workflow recover slow --run faebb8ba-...', then resume it.
```

Unguarded unknown step:

```
Error: Cannot auto-recover: 1 unknown step(s) lack guard expressions — operator acknowledgement required
Unguarded steps: nap
Use --acknowledge-unknown to accept re-execution risk.
```

### Automatic continuation (serve only)

A serve-driven run cut off by shutdown, crash or a dead instance is continued under the same run id when every cut-off step is safe to run again. A planned restart (SIGTERM/SIGINT) parks runs at a step boundary as `interrupted (server_restart)` after `--shutdown-drain-timeout`. A run started locally, or settled by `swamp run doctor --fix`, is never continued.

A run is not continued for: `workflow_missing`, `not_serve_driven`, `cancel_requested`, `opted_out` (`autoContinue: false`), `continued_too_often` (3 times with no step finishing), `definition_changed`, `unguarded_step`, `fan_out_changed`, `nested_run_unsettled` (deferred, re-judged every `--continuation-sweep-interval`, default 30s), `launch_refused`.

Continued runs show `[CONTINUED]` in `swamp run history`; `swamp workflow history get` prints the reason. Needs a datastore with a shared atomic control-plane store; otherwise serve logs `Interrupted runs are not continued automatically: ...`. https://swamp-club.com/manual/reference/workflows#automatic-continuation

## 12. Idempotency with guards

A guard is a skip condition, the inverse of GitHub Actions `if:`. Truthy skips. A CEL error in the guard fails the step. https://swamp-club.com/manual/how-to/make-workflows-idempotent

```yaml
# Skip when the data already exists
guard: "${{ data.latest('provisioner', 'result') }}"

# Skip only when the value matches (re-runs on drift)
guard: "${{ data.latest('vpc', 'result').attributes.cidr == '10.0.0.0/16' }}"

# Check live state
guard: "${{ model.method('dns-checker', 'verify', {'domain': 'app.example.com'}).stdout }}"

# Run only when a condition holds: negate it
guard: ${{ !data.latest("triage", "classify").attributes.shouldRespond }}

# Per forEach iteration
guard: "${{ data.latest('provisioner-' + self.region, 'result') }}"
```

- Guard context: `inputs`, `data`, `model`, `self`, `env`, `vault`, `file`, `run`, `steps`.
- Log line: `skipped deploy-env (guarded) · guard: <expr> → <value>`. Text is cut at 40 chars, lists show `[n items]`, records `{n keys}`.
- `--json` adds `reason`, `guardExpression`, `guardResult` (full value). The run record keeps `skipReason {kind: "guarded", expression, result?}`; `result` only when boolean.
- Checkpoints record which steps completed; guards prove the work happened. Use both. Every step that can be cut off part-way needs a guard that is truthy once its work is done, or serve leaves the run `interrupted (unguarded_step)`. A guard that is always falsy lets the step run twice.

## 13. Cancelling and stuck runs

```bash
swamp workflow cancel <wf> [--run <id>] [--reason '<text>']
swamp workflow cancel --all                         # local runs only; serve runs skipped with a warning
swamp workflow cancel <wf> --server wss://host --run <id>
swamp behavior cancel <behavior>
```

- Ctrl+C or SIGTERM during `run` cancels cooperatively and exits non-zero.
- Completed steps keep their status; `running`/`pending` become `cancelled`. A cancelled run cannot be resumed.
- Through serve: `cancelled` = confirmed stopped; `cancellation_requested` = signal delivered, still active. Needs `run` on the workflow or `admin`. `--all` is not supported with `--server`; use `POST /api/v1/cancel`.

Run tracker: every method and workflow run registers in `.swamp/run_tracker.db` (SQLite, local), heartbeats every 30 s, kept 7 days. https://swamp-club.com/manual/explanation/the-run-tracker

```bash
swamp run history [--active | --all] [--server ws://host:9090]
swamp run doctor            # list stale runs ([STALE])
swamp run doctor --fix      # reap them; workflow runs become interrupted
```

https://swamp-club.com/manual/how-to/cancel-a-stuck-run, https://swamp-club.com/manual/how-to/operational-tasks/clear-stuck-runs

## 14. Schedules

Schedules fire only while `swamp serve` runs. https://swamp-club.com/manual/how-to/run-workflows-on-a-schedule

```yaml
trigger:
  schedule: "0 0 * * *"          # 5-field cron, validated with Croner
  timezone: America/New_York      # IANA name; default = serve host zone
  inputs:
    env: production
    since: "${{ (now() - duration('72h')).format('%F') }}"
  catchUp:
    policy: latest                # none | latest
    maxDelay: 6h                  # required with latest; m/h/d/w; max 31d
  jitter: 900                     # 1..3600 seconds
```

| Field | Rules |
|---|---|
| `timezone` | Requires `schedule`. `+02:00` refused; `Etc/GMT+5` accepted. |
| `inputs` | Values, not schema. Merge: caller > `trigger.inputs` > schema defaults. A clock-only expression is resolved at fire time and recorded. |
| `catchUp` | `latest` fires only the most recent missed slot, once, if within `maxDelay`. Never replays a backlog. Paused slots are not caught up. |
| `jitter` | Random wait after the slot, below the gap to the next slot. Only on-time scheduled fires wait. |

Errors: `trigger.timezone requires trigger.schedule`; `trigger.catchUp.maxDelay: policy 'latest' requires maxDelay, e.g. 6h`; `maxDelay applies only to policy 'latest'`; `maxDelay must be at most 31d`; `trigger.jitter: jitter is at most 3600 seconds`.

Run tags: every cron run carries `swamp.trigger.scheduledFor`; a catch-up run also `swamp.trigger.catchUp: "true"` (read `run.tags` to decline late work).

Serve behavior:
- One scheduled run at a time by default. Raise with `--max-concurrent-scheduled-runs <n>`, `max-concurrent-scheduled-runs` in `.swamp/serve.yaml`, or `SWAMP_MAX_CONCURRENT_SCHEDULED_RUNS`. Separate from `--max-concurrent-runs`.
- A workflow never overlaps itself: a fire while it runs is skipped; while it is queued it waits.
- `swamp serve --no-schedule`, or `schedule: false` in `serve.yaml` + `swamp serve reload`.
- Queue state: `GET /api/v1/health` with a token, `scheduling.schedules[]` (`queued`, `oldestQueuedAt`, `lastQueueDelayMs`, `lastMissed`).
- `lastMissed.reason`: `serve_down`, `paused`, `overlap`. It is current state, cleared by the next fire.

Commands:

```bash
swamp workflow schedule list [--server <url>] [--json]
swamp workflow schedule pause <wf> --reason "stalling serve" --until 2h
swamp workflow schedule resume <wf>
swamp workflow trigger set <wf> --schedule "0 3 * * *" [--timezone Europe/Berlin] [--input k=v] [--catch-up latest --catch-up-max-delay 6h]
swamp workflow trigger get <wf>
swamp workflow trigger remove <wf>
```

- A pause skips cron fires only; manual and webhook runs still run. It lives in the control-plane store (`.swamp/_control/schedule-pauses/` locally), survives reload and restart, follows renames. A non-v3 custom datastore needs `--server`.
- `trigger set` writes a whole override into `serve.yaml`; omitting `--timezone` or `--catch-up` removes them. An override schedule without `--timezone` reads in the serve host zone, never the workflow's `trigger.timezone`. Overrides cannot set jitter.
- `schedule resume` is for schedules. To continue a suspended run use `swamp workflow resume`.

## 15. Webhook triggers

Registered on serve, not in the file: `swamp serve --webhook /hooks/github:my-workflow:$WEBHOOK_SECRET`. POST with `X-Hub-Signature-256: sha256=<hmac>`. Responses: `200 {"status":"queued"}` with `X-Swamp-Run-Id`, `401` bad signature, `413` body > 10 MB, `503` queue full (100). https://swamp-club.com/manual/reference/workflows#webhook-triggers

Map payload to inputs in `trigger.inputs` only:

```yaml
trigger:
  inputs:
    identifier: "${{ webhook.body.data.issue.identifier }}"
    eventType: '${{ webhook.headers["x-linear-event"] }}'
```

A missing field raises and the run does not start; guard optional fields with `has()`. Reading `webhook` in a step input or guard fails with `Unknown variable: webhook`.

## 16. `vaults`, `garbageCollection`, `autoContinue`

`vaults: [roomcontrol, bot-outputs]` caps every vault operation of every run (expressions, `context.vaultService`, sensitive outputs), local and serve:

```
Failed to resolve vault expression vault.get("erp", "password"): Reading vault 'erp' is refused: it is not in the vaults list of workflow 'provision-room'.
```

`validate` catches static names and sensitive-output vaults; dynamic names fail at run time. A resume is held to the recorded and the current list (can narrow, never widen). Older releases reject a file that sets `vaults:`.

`garbageCollection: 14d` sets run retention (runs, logs, evaluated snapshots, wait records; never method outputs). Units `m h d w mo y`, max `1000y`; a count is refused. Precedence: `swamp run gc --older-than` > workflow value > `.swamp.yaml` `garbageCollection.workflowRuns` > `garbageCollection.retention` > `30d`. Workflows pulled from an extension ignore their own value.

`autoContinue: false` leaves every cut-off run `interrupted` for `swamp workflow recover`. Changing it does not count as a definition change.

## 17. Guidance for agents

```yaml
guidance:
  description: Use when a member asks to deploy, ship or release a service to staging or production.
  body: |
    - Inputs: `service` (api, web or worker) and `environment` (staging or production).
    - Before running, ask the member "Deploy <service> to <environment>?" and wait for a yes.
    - A production deploy needs a change ticket. Ask for one in the form CHG-1234 and
      pass it as `ticket`. Never start a production deploy without it.
    - After the run, read its log with workflow_run_logs and report the line that
      starts with "deployed".
```

- `description`: one line, 1-1024 chars, keep under about 250. Start with "Use when". Shown in every search result.
- `body`: markdown, max 32 KiB, self-contained (links to files do not work).
- Never evaluated; editing it does not change the run fingerprint.
- Everyone with `read` on the workflow and their agent sees it. Keep secrets out. Pulled extension workflows bring their author's guidance; read it before pulling.
- Write: when to use, each input and allowed values, what to confirm first, what never to run without confirmation, what to check afterwards, when not to use it.
- Older releases refuse a workflow that sets `guidance`. Upgrade every machine and serve replica first.

https://swamp-club.com/manual/how-to/write-workflow-guidance-for-agents

## 18. CLI

| Command | Purpose |
|---|---|
| `swamp workflow create <name>` | Scaffold. |
| `swamp workflow edit [name]` | `$EDITOR`, or `cat x.yaml \| swamp workflow edit <name>`. `--server` needs stdin. |
| `swamp workflow validate [name]` | Schema, names, deps, cycles, method resolution, vaults. No name = all. |
| `swamp workflow evaluate [name] [--all] [--input k=v]` | Test expressions without running. Clock reads stay unresolved. |
| `swamp workflow get <name> [--graph] [--json]` | Definition; `--graph` draws the DAG. Shows stored `model_method` form. |
| `swamp workflow search [query]` | Terms: text, `tag:k=v`, `tag:k`, `workspace:<n>`, `uses:<name>`. All must match. Needs `v20261207.224720.0-sha.803c3ec9`+. |
| `swamp workflow schema get` | Print the YAML schema. |
| `swamp workflow run <name>` | `--input`, `--input-file`, `--stdin`, `--tag k=v`, `--timeout` (max about 24.8 days), `--fail-on`, `--junit`, `--out`, `--last-evaluated`, `--skip-checks`, `--skip-check`, `--skip-reports`, `--report`, `--json`, `--server`. |
| `swamp workflow history get <name>` | Latest run. |
| `swamp workflow history search [q] --filter '<cel>'` | Fields: `workflowName`, `status`, `startedAt`, `completedAt`, `duration` (ms), `inputs.*`, `tags.*`, `instanceId`, `triggerSource`, `failedStep`, `failureReason`, `approvalRejected`. Limits: 1024 chars, AST depth 24, nesting 2, cost 500. No `now()`. |
| `swamp workflow run search [q]` | `--since`, `--status`, `--workflow`, `--tag`, `--limit` (default 50). |
| `swamp workflow history logs <run-or-wf> [--tail n]` | Run log. |
| `swamp workflow delete <name> -y` | Deletes runs 50 at a time, then the workflow. Re-run to finish a partial delete. |

`--last-evaluated` reuses `.swamp/workflows-evaluated/` and still resolves deferred data expressions and clock reads at step time. It refuses an old-format cache whose expressions read data or step outputs.

## 19. Validation

Rules: UUID v4 `id`; unique `name`; positive `version`; non-negative `concurrency`; string tag values; valid cron; at least one job, one step per job; unique job names, unique step names per job; dependency names exist; no cycles; `${{ inputs.* }}` in definition `globalArguments` must be declared in workflow `inputs`; unknown keys rejected.

```
$ swamp workflow validate multi-stage
Validating: multi-stage
  ✓ Schema validation
  ✓ Unique job names
  ...
  ✓ No cyclic step dependencies in job 'notify'
Summary: 13/13 validations passed
Result: PASSED
```

`swamp workflow get <name> --graph` confirms the order before a first run.

## 20. Common mistakes

| Mistake | Fix |
|---|---|
| Wrapping assert `expr` in `${{ }}` | `expr` is raw CEL. Only `message`, `guard`, inputs use `${{ }}`. |
| Reading a guard as "run if" | Guard truthy = skip. Negate with `!` to run only when a condition holds. |
| Step `dependsOn` naming a step in another job | Step dependencies are same-job only. Depend on the job with `job:`, then read its data with `data.latest()`. |
| Secret in `--input` or resume `--input` | Persisted in run records and evaluated definitions. Pass a vault key name; read with `vault.get`. Rotate any secret already passed. |
| Secret in `env.*` | Not redacted. Use `vault.get`. |
| `name:json` in `--input-file` or a `workflow` step's inputs | `:json` is command-line only. Write YAML under the plain name. |
| Expecting `approve` to continue the run | Approve records; `resume` runs. Or `approve --resume`, or serve auto-resume. |
| `autoResume: true` with post-gate steps that need resume inputs | Auto-resume passes no inputs. Read a fixed vault key instead. |
| Local `approve` against a serve repo expecting auto-resume | Only approvals through serve auto-resume. Use `--server`. |
| No guards on side-effecting steps | Crash recovery needs `--acknowledge-unknown`; serve will not auto-continue. Add guards that are truthy once work is done. |
| `resume --from deploy-staging` on a forEach step | Pass the template name, e.g. `'deploy-${{ self.env }}'`. |
| `resume` without `--run` on a failed run | Plain resume matches only `suspended` runs. |
| `forEach` iterations that depend on each other | Put the loop inside the behavior. |
| `behaviorName: scan-${{ self.ip }}` | Name must be `[a-z0-9_-]`. Carry a separate name field per item. |
| Schedule override in `serve.yaml` expected to use `trigger.timezone` | Pass `--timezone` on `trigger set`. |
| Expecting a scheduled workflow to fire with no serve | Only `swamp serve` fires schedules. |
| `swamp workflow cancel --all` to stop serve runs | Skips serve runs. Use `--server <url> --run <id>`. |
| Reading `steps.x.outputs` from ephemeral data after resume | Outputs are read back from the datastore on resume. Give it a `workflow` lifetime if resume must see it. |
| Upgrading a workflow to `vaults:`, `guidance:` or `garbageCollection:` on a mixed fleet | Older releases reject the file. Upgrade every machine and serve replica first. |
