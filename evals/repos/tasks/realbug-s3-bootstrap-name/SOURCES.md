# realbug-s3-bootstrap-name

- Repo: https://github.com/swamp-club/swamp-extensions (GitHub mirror; upstream review at git.swamp-club.com/swamp-club/swamp-extensions/pulls/117)
- BASE (pre-fix): https://github.com/swamp-club/swamp-extensions/tree/605ac8a1a3f707c608d80433cb431585bece955f
- FIX: https://github.com/swamp-club/swamp-extensions/commit/2d96cb4b18fce12793884b8ae62cfbe6313f4d36 (closes swamp-club #1237)

## PR text (from the commit message)

> fix(s3-bootstrap): remove 'name' from GlobalArgsSchema to fix workflow crash (#1237) (#117)
>
> - Remove the `name` field from `GlobalArgsSchema` in the S3 bootstrap provisioner — it was declared as required but never wired as a workflow input, causing `g.name` to be `undefined` during workflow execution
> - Change `writeResource("state", g.name, ...)` to `writeResource("state", g.bucket_name, ...)`, matching the GCS bootstrap pattern
>
> ## Root Cause
>
> The provisioner's `GlobalArgsSchema` declared a required `name` field intended to be auto-injected by swamp core as the model instance name. When run via a workflow, only `bucket_name`, `region`, `prefix`, and `policy_name` were CEL-resolved from workflow inputs — `name` was absent, so `g.name` was `undefined`. The subsequent `context.writeResource("state", undefined, state)` call triggered core's `.trim()` on the undefined value at `method_execution_service.ts:852`.
>
> ## Reproduction
>
> 1. Before fix: `Cannot read properties of undefined (reading 'trim')` — matches the reporter's error exactly
> 2. After fix: full workflow (`infra.provision` + `configure.run-setup`) completes successfully

## Fix diff (trimmed)

```diff
--- a/workflows/s3-bootstrap/extensions/models/_lib/provisioner_impl.ts
+++ b/workflows/s3-bootstrap/extensions/models/_lib/provisioner_impl.ts
 export const GlobalArgsSchema = z.object({
-  name: z.string().describe(
-    "Instance name for this provisioner (used as the unique identifier).",
-  ),
   bucket_name: z.string().min(3).max(63).regex(
--- a/workflows/s3-bootstrap/extensions/models/provisioner.ts
+++ b/workflows/s3-bootstrap/extensions/models/provisioner.ts
-          const handle = await context.writeResource("state", g.name, state);
+          const handle = await context.writeResource(
+            "state",
+            g.bucket_name,
+            state,
+          );
```

## Why it is visible at BASE

- `_lib/provisioner_impl.ts`: `GlobalArgsSchema` has `name: z.string()` (required), described as the instance name.
- `provisioner.ts`: `provision` runs `ensureBucket`, `hardenBucket`, `ensurePolicy`, then `context.writeResource("state", g.name, state)`.
- `extensions/workflows/bootstrap-s3-datastore.yaml`: the `provision` step's description says the instance "must be pre-created with globalArguments wired to the workflow inputs" and lists only `bucket_name`, `region`, `prefix`, `policy_name`. The README's setup section lists the same four (and its CLI example passes only `--global-arg bucket_name=... --global-arg region=...`). Nothing sets `name`.
- Swamp does not inject the instance name into globalArguments; that is Swamp knowledge, and the mismatch itself is in the files.

## Checks

- BASE has `name` in the schema and `writeResource("state", g.name, ...)`; FIX removes both.
- Behavior-type bug; `swamp workflow validate` checks the workflow file and would not see it (the workflow also lives in `extensions/workflows/`, which validate does not scan).
- No STRIP: the repo-root CLAUDE.md is contributor rules (codegen, testing), with no AI prohibition and nothing about this bug.
