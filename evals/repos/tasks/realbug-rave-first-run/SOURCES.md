# realbug-rave-first-run

- Repo: https://github.com/mesgme/rave-swamp
- BASE (pre-fix): https://github.com/mesgme/rave-swamp/tree/582c28c0772b26e112fa92dc72d1331849eeed7f
- FIX: https://github.com/mesgme/rave-swamp/commit/3b13d6cb823e6cb2dbbeb65befc206390357f585

## Commit message

> Fix confidence-decay-sweep failing on first run
>
> The compute step in confidence-decay-sweep read currentScore and
> lastValidated via CEL from the confidence model's own stored data.
> On first run no record exists, so data.latest(...).attributes errors
> with "No such key: attributes" and every compute step fails.
>
> Makes both inputs optional in the engine schema. The model now reads
> them from its stored resource itself (same readResource call it already
> used for previousScore tracking), defaulting to:
>   - currentScore → 1.0  (start optimistic, evidence pulls it down)
>   - lastValidated → now  (Δt = 0, no initial decay)
>
> Removes the currentScore and lastValidated inputs from all 15 jobs in
> the confidence-decay-sweep workflow — they were redundant with the
> model's own resource read.

## Fix diff (trimmed)

```diff
--- a/extensions/models/rave_confidence_engine.ts
+++ b/extensions/models/rave_confidence_engine.ts
       arguments: z.object({
-        currentScore: z.number(),
-        lastValidated: z.string(),
+        currentScore: z.number().optional(),
+        lastValidated: z.string().optional(),
         currentStatus: z.string(),
@@
-        // Read previous score for transition tracking
+        // Read prior record for previousScore tracking and optional arg defaults.
+        // Falls back to first-run defaults when no record exists yet.
         let previousScore: number | null = null;
+        let currentScore = args.currentScore ?? 1.0;
+        let lastValidated = args.lastValidated ?? computedAt;
         try {
-          const prev = await context.readResource("confidence", "current");
-          previousScore =
-            (prev as { confidenceScore: number }).confidenceScore ?? null;
+          const prev = await context.readResource("confidence", "current") as {...};
+          previousScore = prev.confidenceScore ?? null;
+          if (args.currentScore === undefined) currentScore = prev.confidenceScore ?? 1.0;
+          if (args.lastValidated === undefined) lastValidated = prev.computedAt ?? computedAt;
         } catch {
-          // No previous record — first run
+          // No previous record — first run, use defaults
         }
--- a/workflows/workflow-fd0aacde-a1bc-46d1-bd64-3b1a8c239263.yaml
+++ b/workflows/workflow-fd0aacde-a1bc-46d1-bd64-3b1a8c239263.yaml
@@ (same hunk in all 15 jobs)
           inputs:
-            currentScore: ${{ data.latest("confidence-claim-branch-protection-001", "current").attributes.confidenceScore }}
-            lastValidated: ${{ data.latest("confidence-claim-branch-protection-001", "current").attributes.computedAt }}
             currentStatus: "active"
```

## Why it is visible at BASE

- The workflow's `compute` steps call `methodName: compute` on `confidence-claim-<x>` and feed it `data.latest("confidence-claim-<x>", "current")...`: the step reads the data that only the same step writes.
- `rave_confidence_engine.ts`: `currentScore: z.number()` and `lastValidated: z.string()` are required; the method writes `writeResource("confidence", "current", ...)`; and it already has a `try { readResource("confidence","current") } catch { // No previous record — first run }`, showing the author knew the record can be missing.
- Each step has `allowFailure: true`, so the failures don't fail the run.

## Checks

- BASE has the two `data.latest(..."current")` inputs in every job and required args; FIX removes the inputs and makes the args optional.
- `swamp workflow validate confidence-decay-sweep` (swamp 20261220.234414.0) at BASE: passes. Validate does not catch the bug.
- No STRIP: CLAUDE.md is the swamp managed section plus a project description; no file at BASE mentions this failure.
