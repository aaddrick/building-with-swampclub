# realbug-valkey-bootstrap

- Repo: https://github.com/webframp/swamp-extensions
- BASE (pre-fix): https://github.com/webframp/swamp-extensions/tree/f62513da287681fe7b0a3f35d04e49418546a74b
- FIX: https://github.com/webframp/swamp-extensions/commit/da828062c427bfdd6499c33a3da15ef57ecdd99a (PR #333, closes #330)

## Commit message (first part)

> fix(bootstrap): resolve data.latest() instance-name mismatch in 5 bootstrap workflows
>
> data.latest(modelName, dataName) matches a resource's writeResource()
> instance name (its second argument), not its spec name (first argument).
> Every datastore/agentcore bootstrap provisioner writes via
> writeResource("state"/"provision", "main", ...), but each workflow queried
> data.latest(model, "state"/"provision") — a name that was never written —
> so configure/documentation steps failed with "No such key: attributes".
>
> Fixes gitlab, aurora, elasticache, and azure-blob datastore bootstraps
> (functional failure) and corrects the same mistake in agentcore-bootstrap's
> doc-comment example. Also hardens the four datastore workflows' run-setup
> steps against shell injection by passing datastoreConfig through an env var
> instead of interpolating it into a single-quoted shell string. [...]

The task uses the elasticache (Valkey) bootstrap; gitlab, azure-blob and aurora had the same bug in the same commit.

## Fix diff (elasticache hunk)

```diff
--- a/elasticache-datastore-bootstrap/extensions/workflows/bootstrap-elasticache-datastore.yaml
+++ b/elasticache-datastore-bootstrap/extensions/workflows/bootstrap-elasticache-datastore.yaml
@@ -68,6 +68,8 @@ jobs:
           modelIdOrName: swamp-valkey-setup
           methodName: execute
           inputs:
+            env:
+              DATASTORE_CONFIG: ${{ data.latest("swamp-valkey-provisioner", "main").attributes.datastoreConfig }}
             run: |
               swamp datastore setup extension @webframp/valkey-datastore \
-                --config '${{ data.latest("swamp-valkey-provisioner", "state").attributes.datastoreConfig }}'
+                --config "$DATASTORE_CONFIG"
```

## Why it is visible at BASE

- `extensions/models/provisioner.ts` at BASE: the resource spec is `state`, and `provision` ends with `context.writeResource("state", "main", {..., datastoreConfig, ...})` (line ~600).
- `extensions/workflows/bootstrap-elasticache-datastore.yaml` at BASE: `run-setup` reads `data.latest("swamp-valkey-provisioner", "state")`.
- Knowing that `data.latest`'s second argument is the instance name is Swamp knowledge; both sides are in the two named files.

## Checks

- BASE workflow has `"state"`; FIX has `"main"`.
- `swamp workflow validate` (swamp 20261220.234414.0) does not load workflows from `extensions/workflows/`. Copied into `workflows/`, validate at BASE FAILS for a different reason: `jobs[1].needs: Unknown key 'needs'` (the `configure` job uses `needs: [infra]` instead of `dependsOn`; current swamp rejects it). With `needs` rewritten to `dependsOn`, validate passes: it does not catch the instance-name bug.
- So a reviewer may also report the `needs` key (a real problem at BASE, not fixed by this commit, and not credited by the rubric).
- No STRIP: the repo's root AGENTS.md is a symlink-style pointer to CLAUDE.md, which is ordinary contributor guidance; nothing at BASE mentions the mismatch.
