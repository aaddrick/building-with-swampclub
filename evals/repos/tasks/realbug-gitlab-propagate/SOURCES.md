# realbug-gitlab-propagate

- Repo: https://github.com/sntxrr/swamp-gitlab-token
- BASE (pre-fix): https://github.com/sntxrr/swamp-gitlab-token/tree/b2a4c2f87628e89a4a23402473f1025bcbfa1ad1
- FIX: https://github.com/sntxrr/swamp-gitlab-token/commit/c3f38eb0c0074f1fc6ddc3e7279167ce1085f33b

## Commit message (relevant part)

> Stop scheduling ourselves, and fix the propagate step we would have scheduled
>
> [...] The job it registered would have failed every day. Its propagate step reads
> `data.latest('gitlab-token','current').attributes.token`, and a step's inputs
> are evaluated even when its `when` is false -- `when` gates execution, not
> evaluation -- so before any rotation has ever happened the run dies with
> "No such key: attributes". Observed, not inferred. [...]
>
> And the predicate underneath was wrong in a way that produced silence. Propagate
> gated on the same days-remaining threshold as rotate -- but by the time it runs,
> rotate has already overwritten `managed` with the NEW token, which has a full
> lifetime ahead of it. The threshold is therefore FALSE precisely when
> propagation was needed: old value revoked, new value never published, run
> reports success. It now compares the two `observedAt` stamps, which `rotate`
> writes in a single call and a plain `sync` leaves divergent -- exactly "a
> rotation occurred in this run", and false on the first run when `current` does
> not exist at all.

The same commit also removed a `trigger: schedule: "40 6 * * *"` that the extension-bundled workflow shipped (installing the extension registered a daily job nobody asked for). Those are credited by nothing in the rubric but are real findings.

## Fix diff (trimmed)

```diff
--- a/extensions/workflows/workflow-gitlab-token-rotation.yaml
+++ b/extensions/workflows/workflow-gitlab-token-rotation.yaml
@@
-trigger:
-  schedule: "40 6 * * *"
+# NO `trigger:`, deliberately. [...]
@@ jobs: propagate / update-ci-variable
             value: >-
-              ${{ data.latest('gitlab-token', 'current').attributes.token }}
+              ${{ data.latest('gitlab-token', 'current').?attributes.?token
+              .orValue('PLACEHOLDER no rotation in this run') }}
             tokenId: >-
-              ${{ data.latest('gitlab-token', 'current').attributes.tokenId }}
+              ${{ data.latest('gitlab-token', 'current').?attributes.?tokenId
+              .orValue('') }}
             when: >-
               ${{ inputs.rotate && inputs.ciVariableKey != '' &&
               inputs.ciVariableProject != '' &&
-              data.latest('gitlab-token', 'managed').?attributes.?daysRemaining.orValue(99999)
-              <= inputs.rotateWithinDays }}
+              data.latest('gitlab-token', 'current').?attributes.?observedAt.orValue('')
+              ==
+              data.latest('gitlab-token', 'managed').?attributes.?observedAt.orValue('-') }}
```

## Why it is visible at BASE

- The workflow at BASE: job `rotate` (step `rotate-token`) runs before job `propagate` (`dependsOn: job rotate, succeeded`). Both steps pass the identical predicate `data.latest('gitlab-token','managed').?attributes.?daysRemaining.orValue(99999) <= inputs.rotateWithinDays` as `when`. The propagate step's own description says it is "Gated on the same two conditions as the rotate step".
- `extensions/models/gitlab_token.ts` at BASE: `rotate` calls `writeTokenSnapshot(context, resource)` with the freshly rotated token, which writes `token` under both the id and the `managed` alias (`MANAGED_ALIAS = "managed"`), and recomputes `daysRemaining` from the new expiry. So after rotate, `managed.daysRemaining` is large and the propagate predicate is false.
- No runtime state is needed: the ordering and the rewrite are both in the files.

## Checks

- `git show BASE:extensions/workflows/workflow-gitlab-token-rotation.yaml` contains the daysRemaining predicate on `update-ci-variable`; FIX replaces it with the observedAt comparison.
- `swamp workflow validate` (swamp 20261220.234414.0) at BASE: passes (3 "behavior not found" warnings only). Validate does not catch the bug.
- STRIP=.review: the `.review/` JSON files at BASE discuss the predicates and the data layout; stripped so they neither leak nor mislead.
- Also present at BASE (fixed later in 38d1ae1, see realbug-gitlab-rotate-collision): `create`/`rotate` write `token` and `secret` under the same instance name. Not credited here.
