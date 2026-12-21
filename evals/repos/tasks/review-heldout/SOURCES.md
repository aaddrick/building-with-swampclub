# Sources for review-heldout

All quotes are from the live Swamp manual, fetched 2026-12-21. Pinned binary: swamp 20261220.234414.0-sha.4332d1f6. Both workflows and both behavior definitions pass `swamp workflow validate` and `swamp behavior validate`. None of the planted flaws is caught by either command.

## Flaw 1: `check-schema` assert has no `dependsOn` on `apply-migrations`

https://swamp-club.com/manual/reference/workflows#step
> A step is a single unit of work within a job. Steps with no dependencies on each other execute in parallel.

https://swamp-club.com/manual/explanation/the-workflow-execution-model
> A DAG makes the dependencies explicit: if step B does not depend on step A, the engine runs them at the same time without the author having to think about it. The cost is that the author must declare dependencies rather than rely on line order

https://swamp-club.com/manual/how-to/verify-infrastructure-with-assert-steps
> Place assert steps after the step that collects data. Use dependsOn so the assert waits for the data-producing step to finish, then reference its output with data.latest() in the expr field

Checked against the pinned binary: a job with a 2-second producer step and an assert that reads `data.latest()` of the producer with no `dependsOn`. On the second run the assert saw the first run's value ("saw one" when the input was "two"). On the first run it errored because no data existed yet.

## Flaw 2: `publish` job depends on `migrate` with `completed`

https://swamp-club.com/manual/reference/workflows#trigger-conditions
> completed — The dependency completed (succeeded or failed)

https://swamp-club.com/manual/explanation/the-workflow-execution-model
> The most common condition is succeeded — the step runs only when its dependency succeeded. Two other triggers change that behavior: failed runs the step only when a dependency failed, and completed runs it regardless of outcome.
> A cleanup step triggered on completed tears down temporary resources whether the workflow succeeded or not.

## Flaw 3: `.?` / `orValue('')` on the required `export` output in `push-cdn`

https://swamp-club.com/manual/reference/cel-expressions#optional-select-
> Regular . access throws when the receiver is null — this is intentional, as it catches real bugs where data is expected to exist. Use .? only when the data genuinely might not exist (e.g., prior-cycle artifacts in rework loops, optional cross-behavior references).

From the "When to Use .? vs ." table on the same page:
> Step depends on another step's output — . — Data must exist — a missing value is a real bug
> Required behavior output in same workflow — . — Throw early if the contract is violated

## Flaw 4: `lifetime: 1d` on `release` records that `catalog-rollback` reads later

https://swamp-club.com/manual/reference/workflows#lifetime
> Lifetime — How long data is retained. … Duration string — 1h, 5m, 10d, 2w, 1mo, 10y

https://swamp-club.com/manual/explanation/data-lifetimes
> Duration lifetimes (1h, 7d, 30d, 1y) express data that is valid for a bounded window. The window is wall-clock time from creation, not tied to any execution.
> Downstream behaviors that read the cached data within the hour get a fast lookup; after the hour, the stale data is collected
> The result of a behavior that provisions a VPC should be infinite — the VPC ID is referenced by other behaviors indefinitely, and deleting the data would break those references.

https://swamp-club.com/manual/explanation/the-data-layer
> swamp data gc enforces both lifetime expiry and version retention limits.

Checked against the pinned binary: a step wrote data with `lifetime: 1m`. After 70 seconds, `swamp data gc` reported "deleted 1 expired items, 3 excess versions reclaimed", and `swamp data get` then returned `Data not found`, so the latest version went too. In a freshly initialized repo the data was not removed until gc ran (no automatic pass happened within 70 seconds). The flaw therefore takes effect at the first gc pass after a day, whether manual or automatic.

## Flaw 5: `verify` method has no `kind` and no lifecycle transition

https://swamp-club.com/manual/reference/extensions/lifecycles#method-kinds
> Method kind — Gated — Moves state
> read, list — No — Never
> create, update, delete, action, or no kind — Yes — When its transition has a to
> A mutating method with no transition is always refused.

Same page, transitions field:
> transitions — Maps a method name to the states it may run from and the state it moves to.

Checked against the pinned binary with a minimal lifecycle type: a no-kind method with no transition failed in a workflow step with `Method "ver" cannot run on "lc1" in state "live". Methods allowed from it: pub (to "live"), retire (to "retired").`

## Flaw 6: `rollbackOnFailure: true` on `catalog-cdn` `publish`

https://swamp-club.com/manual/reference/behavior-definitions#methoddata
> When rollbackOnFailure is true, the method's data writes use deferred-latest commit semantics: writes are held in a staging area during execution and committed atomically when the method succeeds. If the method fails, all staged writes are discarded — no partial data is persisted.
> Do not enable rollbackOnFailure on methods that interact with external systems (cloud infrastructure, APIs, databases, instruments) where writes reflect real-world state changes that cannot be undone by discarding data.

https://swamp-club.com/manual/explanation/behaviors-types-and-methods#write-atomicity
> If a method provisions three VMs in a cloud provider, writes their IDs to the data layer, then fails provisioning a fourth, rollback discards the records of VMs 1–3 — but those VMs still exist in the cloud. The data layer now says they do not exist. This is worse than partial writes: it is a silent divergence between what Swamp knows and what is actually running.

## Distractor (a): `.?` / `orValue('')` on the `live` pointer for `previousReleaseId`

https://swamp-club.com/manual/reference/cel-expressions#optional-select-
> Prior-cycle artifact that may not exist yet — .? — First iteration has no prior data
> Optional cross-behavior reference — .? — The referenced behavior may not have run

https://swamp-club.com/manual/reference/data
> data.latest() and data.version() return null when the data item does not exist. Use the .? (optional select) operator to chain through null safely instead of throwing, and .orValue() to provide inline defaults

The `live` pointer is written by the previous run's `publish`. Before the first release it does not exist, and `''` is a sensible "no previous release" value.

## Distractor (b): `lifetime: workflow` on `export`, read by the later `publish` job

https://swamp-club.com/manual/explanation/data-lifetimes
> The distinction between job and workflow matters in multi-job workflows. A job-scoped artifact is garbage-collected when its job completes, even if the workflow continues. A workflow-scoped artifact survives until the entire run ends. Choose job when a later job in the same workflow should not see the data; choose workflow when it should.

https://swamp-club.com/manual/reference/workflows#lifetime
> workflow — Lives until the workflow completes
