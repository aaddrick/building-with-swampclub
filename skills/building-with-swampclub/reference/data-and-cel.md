# Reference: Data and CEL

The data layer (versioned resources and files, lifetimes, GC, tags, renames), the `swamp data` CLI, the CEL expression language, and the tools that show what happened in a repository.

Snapshot 2026-12-20. The live manual wins on conflict: https://swamp-club.com/manual/reference/data and https://swamp-club.com/manual/reference/cel-expressions

## Contents

1. The data model
2. Versions, `latest`, storage layout
3. Lifetimes
4. Garbage collection and retention
5. Tags and provenance
6. Naming rules: one kind, one owner, spec changes, `vary`
7. Delete and rename markers
8. Sensitive outputs
9. `swamp data` CLI
10. Query predicates, `--select`, `--single`, paging
11. CEL syntax and where it is evaluated
12. CEL namespaces
13. Data functions
14. Null safety, operators, built-ins, clock, macros
15. Data values in shell commands
16. Foreign template syntax and `literal()`
17. Inspecting activity: audit, summarise, run history
18. Common mistakes

---

## 1. The data model

Data, not calls, is how behaviors compose. Every method run writes versioned, immutable data; any other behavior reads it with `data.latest("<behavior>", "<dataName>").attributes.<field>`. The shared contract is the data name and its schema, so adding a consumer changes no producer. `context.runModel()` exists for synchronous orchestration inside a method but couples caller to callee; use it only when the next decision depends on the outcome mid-method. https://swamp-club.com/manual/explanation/the-data-layer

A behavior type declares output specs:

| Kind | Fields | Notes |
|---|---|---|
| Resource | `schema` (Zod), `lifetime`, `garbageCollection`, `description`, `tags`, `sensitiveOutput`, `vaultName` | Stored as `application/json`. Schema mismatch on write is a warning, not an error. |
| File | `contentType`, `lifetime`, `garbageCollection`, `streaming`, `description`, `tags` | `streaming: true` = line-append mode (`writeLine`, `writeStream`, `getFilePath`); otherwise `writeAll`/`writeText`. |

`command/shell` declares resource `result` (`infinite`) and streaming file `log` (`text/plain`, `infinite`). Its `result` holds `exitCode`, `executedAt`, `command`, `durationMs`, `stdout`, `stderr`. Each run also writes reports `report-swamp-method-summary` (markdown) and `report-swamp-method-summary-json`. https://swamp-club.com/manual/reference/data#output-types

## 2. Versions, `latest`, storage layout

- Every write to a data name is a new integer version from 1. Data is never updated in place.
- `latest` is a file holding the current version number. The name `latest` is reserved (case-insensitive).
- Each version has a SHA-256 `checksum` in `metadata.yaml`.

```
.swamp/data/
  {behavior-type-path}/        # e.g. command/shell
    {behavior-id}/
      {data-name}/
        1/ metadata.yaml raw
        2/ metadata.yaml raw
        latest                 # "2"
```

`metadata.yaml` fields: `id`, `name`, `version`, `contentType`, `lifetime`, `garbageCollection`, `streaming`, `tags`, `ownerDefinition {ownerType, ownerRef, workflowId?, workflowRunId?}`, `createdAt`, `size`, `checksum`.

Durability: writes are atomic but not fsynced by default. A power cut on ext4 can publish an empty `latest`. Set the datastore's `durable` setting where data records real infrastructure state that a later run reads back. A v3 datastore's committed versions are already durable. https://swamp-club.com/manual/explanation/the-data-layer#durability-across-a-power-cut

Offline checkouts that write through serve get renumbered on reconnect; an offline version becomes `latest` only when observed more than 5 minutes after the current latest, else the current latest is restated with tag `_swamp.restates`. https://swamp-club.com/manual/reference/data#latest-after-an-offline-rebase

## 3. Lifetimes

| Value | On disk | Expires |
|---|---|---|
| `ephemeral` | No, memory only | When the process exits. Budget 512 MB, `SWAMP_EPHEMERAL_BUDGET=1g` (`256m`, `2048m`). Over budget: `EphemeralBudgetExceededError`. |
| `job` | Yes | When the workflow run no longer exists. Needs `workflowId` + `workflowRunId` in the owner, else never. |
| `workflow` | Yes | Same rule as `job`. |
| Duration `1h`, `5m`, `10d`, `2w`, `1mo`, `10y` | Yes | When `createdAt + duration` is past. `0h`/`0d` normalize to `workflow`. `mo` = 30 days, `y` = 365. |
| `infinite` | Yes | Never by its own policy. Default for many types incl. `command/shell`. |

Expiry is judged per spec by that spec's newest version above the newest delete/rename marker. When it has expired, every version of the spec goes, even if the name's latest is live. https://swamp-club.com/manual/reference/data#expiration-rules

Choosing (https://swamp-club.com/manual/explanation/data-lifetimes):

| Data | Lifetime |
|---|---|
| Live inventories (pods, ASG members), intermediate step results | `ephemeral` |
| Expensive intermediate steps you may need to resume | `workflow` (survives a crash, cleaned with the run) |
| Artifacts a later job in the same run must not see | `job` |
| Reports valid for a window, caches | duration (`7d`, `1h`) |
| Provisioned resource IDs, compliance evidence, baselines | `infinite` |

Override per step without touching the definition:

```yaml
steps:
  - name: list-instances
    task: { type: behavior, behavior: instance-lister, methodName: execute }
    dataOutputOverrides:
      - specName: result
        lifetime: ephemeral
      - specName: log
        lifetime: ephemeral
  - name: report
    dependsOn: [{ step: list-instances, condition: { type: succeeded } }]
    task:
      type: behavior
      behavior: instance-reporter
      methodName: execute
      inputs:
        run: "echo \"Instances: ${{ data.latest('instance-lister', 'result').attributes.stdout }}\""
```

The downstream `data.latest()` in `task.inputs` is deferred to step time, which is why it can read ephemeral data. After the run, `swamp data list instance-lister` shows only reports. Ephemeral data has an empty `path`, and a crash loses it: the run must restart. https://swamp-club.com/manual/how-to/core-operations/use-ephemeral-data-in-workflows

`dataOutputOverrides` fields: `specName` (required), `lifetime`, `garbageCollection`, `tags` (merged), `vaultName` (may be an expression), `vary`. A step override merges field by field with the definition's `resources.<specName>`; the step wins per field. https://swamp-club.com/manual/reference/workflows#dataoutputoverride

## 4. Garbage collection and retention

`garbageCollection` policy on a spec:

| Value | Keeps |
|---|---|
| integer N | N newest versions, plus the newest version of each other spec writing the same name |
| duration `7d` | Versions inside the window, plus the name's newest and each spec's newest |

Each spec's newest version is protected because reads by spec return it. A delete or rename marker ends that protection. Versions written without a spec are not protected. https://swamp-club.com/manual/reference/data#garbage-collection-policy

Commands:

| Command | Removes |
|---|---|
| `swamp data gc [--dry-run] [-y]` | Phase 1: repo `garbageCollection.data` cutoff (if set). Phase 2: expired data. Phase 3: versions over policy. |
| `swamp data prune [--dry-run] [-y]` | Data whose owning definition no longer exists (deleted or moved namespace). Irreversible. |
| `swamp run gc [--dry-run] [--older-than 30d] [--workflow <wf>]` | `.swamp/workflow-runs/`, `.swamp/outputs/`, evaluated snapshots. Never running or suspended runs. |

`prune` is separate from `gc` on purpose: a branch switch can make a definition vanish and return. `gc` enforces declared policy and is safe unattended; `prune` infers orphanhood and prompts. https://swamp-club.com/manual/explanation/the-data-layer#orphaned-data

`autoGc: true` in `.swamp.yaml`: integer policies are enforced at each `save()`, and a full GC runs after each method's completed event. Errors there are warnings only. https://swamp-club.com/manual/reference/data#swamp-data-gc

Repository retention in `.swamp.yaml` (https://swamp-club.com/manual/how-to/operational-tasks/configure-retention):

```yaml
garbageCollection:
  retention: 30d       # workflow runs, snapshots, method outputs, audit logs
  automatic: true      # serve: 5 min after start, then hourly; CLI: at end of a writing command, max once/hour
  outputs: 7d
  audit: 90d
  data: 90d            # opt-in: removes EVERY version of a name whose latest is older, even infinite
  autoDefinitions: 60d # opt-in: idle auto-definitions; needs data set too
```

Check with `swamp doctor datastores --retention` (exits non-zero when items are past cutoff). Restart serve after changing `audit`. Removed history explains itself:

```
Error: Data not found: "result" for behavior "hello"; data before 2026-10-16T16:59:59.969Z has been reaped by retention (1m)
```

Version numbers are never reused after retention empties a name. https://swamp-club.com/manual/explanation/data-lifetimes#repository-retention

## 5. Tags and provenance

Tags are resolved in order, later wins: type auto-tag, definition tags, spec defaults, method write overrides, `specName` auto-tag, workflow step tags, runtime `--tag`, `dataOutputOverrides` tags. Then Swamp stamps `modelName`; no source can set it (a warning names the source). https://swamp-club.com/manual/reference/data#tag-resolution-chain

| Tag | Auto | Meaning |
|---|---|---|
| `type` | yes | `resource`, `file` or `report`. Required on all data. |
| `specName` | yes | Output spec name. |
| `modelName` | yes | Behavior that wrote it. |
| `initiatedBy` | when known | `user:<name>` or `ghost`. |

Provenance also records the method, workflow run and timestamps, so a bad artifact traces to its execution. https://swamp-club.com/manual/explanation/the-data-layer#tags-and-provenance

## 6. Naming rules: one kind, one owner, spec changes, `vary`

- Names: non-empty; no `..`, `/`, `\`, null; not `latest`.
- Portability: `<>:"|?*` or control chars are refused on Windows and warned elsewhere; reserved device names and trailing dot/space warn. Join parts with `-`, not `:`. This includes `vary` suffixes.
- One write per name per run: a method that writes one instance name twice in a run, under one spec or two, fails with `Duplicate data instance name 'x' (already written as resource 'state' in this run)`. The first write is already stored, and any outside call already made (*tested* on 20261220.234414.0).
- One kind per name: a name written as a file cannot get a resource version. `Duplicate data instance name 'x' (version 1 was written as file 'blob'; delete it with swamp data delete store x before writing it as a resource)`.
- One owner per name: new versions must share `ownerType` + `ownerRef` (`model-method`, `workflow-step`, `manual`).
- Spec change across runs: allowed with warning `data_spec_change`. Reads by name return the newest whatever its spec; reads by spec (`specName ==`, `data.findBySpec`, `context.readModelData`, `model.<b>.resource.<spec>.<name>`) still find the other spec. Give each spec its own data name.
- `vary: [environment]` appends the resolved input values to the data name, giving distinct items per environment or per `forEach` iteration. Read one with `data.latest("scanner", "result", ["dev"])`.

https://swamp-club.com/manual/reference/data#one-kind-per-data-name

## 7. Delete and rename markers

- A deletion marker is a version with `lifecycle: "deleted"`.
- `swamp data rename <behavior> <old> <new>` copies the latest to version 1 of the new name and writes a tombstone with `renamedTo` on the old name. Lookups of the old name without a version follow forward references up to 5 levels.
- Any producer that still writes the old name overwrites the forward reference. The command warns: `Update them to use "execution-result" instead.`
- `swamp data delete <behavior> <old>` on a renamed name deletes only the tombstone; old-name lookups then fail with `Data not found`.
- `_lifecycle` and `_lifecycle_intent` cannot be deleted or renamed (`lifecycle_reserved`). See `reference/lifecycles.md`.

https://swamp-club.com/manual/reference/data#rename-markers

## 8. Sensitive outputs

Mark a field `z.string().meta({ sensitive: true })`, or the whole spec `sensitiveOutput: true`. The value goes to a vault; the persisted data holds a reference:

```yaml
apiKey: "${{ vault.get('my-secrets', 'command-shell-abc-execute-apiKey') }}"
publicId: "pk_12345"
```

Vault choice: field `vaultName` > step `dataOutputOverrides.vaultName` > definition `resources.<spec>.vaultName` > spec `vaultName` > `.swamp.yaml` `defaultVault` > first available. No vault = error. Key format: `{sanitized-type}-{behavior-id}-{method}-{field-path}`.

Inside an expression a sensitive field is the real value (guards compare it normally). Once it leaves the expression it never reaches a command line or a plaintext file: shell steps get it through an env var, caches store the reference, reports show `***`. Tags, labels, `forEach` names and data-name suffixes get a `sensitive-<vault>.<key>` placeholder, so a tag filter on a secret never matches. https://swamp-club.com/manual/explanation/the-data-layer#sensitive-fields-and-redaction

## 9. `swamp data` CLI

All accept `--json`, `--server`, `--token`, `--repo-dir`.

| Command | Notes |
|---|---|
| `swamp data list [behavior] [--type resource\|file\|report] [--workflow <wf>] [--run <id>]` | Grouped by kind. |
| `swamp data versions <behavior> <name>` | `version`, `createdAt`, `size`, `checksum`, `isLatest`. |
| `swamp data query '<predicate>' [--select] [--single] [--sort] [--cursor] [--limit]` | Main read path. Section 10. No predicate at a TTY opens a TUI; non-interactive without one errors. |
| `swamp data search [query]` | Filters: `--type`, `--lifetime`, `--owner-type`, `--workflow`, `--behavior`, `--content-type`, `--since`, `--output`, `--run`, `--tag K=V`, `--streaming`, `--limit` (50). |
| `swamp data rename <b> <old> <new>` | Section 7. |
| `swamp data delete <b> <name> [--version N] [-y]` | Without `--version` removes every version. `--prefix`/`--all` batch modes are local only. |
| `swamp data gc`, `swamp data prune` | Section 4. |
| `swamp data get <b> <name>` | Deprecated, warns every run. Use `query --single`. |

Read one artifact:

```bash
swamp data query 'behaviorName == "my-greeter" && name == "result" && isLatest' --single --json --select content
swamp data query 'behaviorName == "my-greeter" && name == "result" && version == 1' --single --json --select content
```

`--single --json` returns the query record (payload in `content`, plus `workflowRunId`, `stepName`), not the old `data get` object (no `ownerDefinition`, `checksum`, `contentPath`). https://swamp-club.com/manual/how-to/core-operations/query-and-manage-data

## 10. Query predicates, `--select`, `--single`, paging

Predicates see record fields as top-level names, not `data.`-prefixed. https://swamp-club.com/manual/reference/data#querying

Fields: `id`, `name`, `version`, `createdAt`, `attributes`, `tags`, `modelName` (alias `behaviorName`), `modelType`, `specName`, `dataType`, `contentType`, `lifetime`, `ownerType`, `streaming`, `size`, `content`, `ns`. The unknown-field error also lists `garbageCollection`, `isLatest`, `jobName`, `modelId`, `ownerRef`, `source`, `stepName`, `workflowName`, `workflowRunId` and functions `latestRun("<workflow>")`, `model("<name or id>")`, `behavior("<name or id>")`.

```bash
swamp data query 'behaviorName == "scanner" && specName == "result"' --json
swamp data query 'dataType == "resource" && attributes.exitCode == 0'
swamp data query 'tags.env == "prod"'
swamp data query 'name.contains("result")'
swamp data query "modelName == 'golden-gce' && attributes.components.exists(c, c.name == 'openssl')"
swamp data query 'dataType == "resource"' --select '{"name": name, "behavior": behaviorName, "size": size}'
```

- `attributes` and `content` load from disk only when referenced; otherwise the query runs on the catalog.
- Missing attribute or tag key: the record is excluded, no error. In `--select`, it projects `null`.
- Results are latest versions unless the predicate references `version` (the paging examples add `version >= 1` to see every version).
- `--single`: exactly one match. None = `QUERY_NO_MATCH`, several = `QUERY_MULTIPLE_MATCHES`, exit 1. Conflicts with `--limit`, `--sort`, `--cursor`.
- `--sort createdAt|size|tags.<key>[:asc|desc]`. `attributes.*` cannot be sorted. Sorted without `--limit` returns at most 10000. A full page returns `nextCursor`; pass it with `--cursor` and the same predicate and sort.
- `--limit` reached sets `"limited": true`.
- Predicates have no clock: `now()` matches nothing.
- Find large items without loading them: `swamp data query 'size > 67108864' --select '{"model": modelName, "name": name, "version": version, "size": size}' --sort size:desc --limit 20`.

## 11. CEL syntax and where it is evaluated

`${{ <cel> }}` in a YAML value. A whole-value expression keeps its type (number, bool, list, map); mixed with text it becomes a string. https://swamp-club.com/manual/reference/cel-expressions

| Location | Context |
|---|---|
| Definition `globalArguments`, `inputs` defaults | `model`, `self`, `env`, `vault`, `data`, `file` |
| Workflow step `task.inputs`, `guard`, assert `expr`/`message`, `forEach.in`, task target | `model`, `self`, `inputs`, `env`, `vault`, `data`, `file`, `run`, `steps`, `webhook`* |
| `dataOutputOverrides` | `model`, `self`, `env`, `vault`, `data`, `file` |
| Datastore and repo config | `env`, `vault` only |
| `swamp data query` predicate and `--select` | record fields only |
| `workflow history search --filter` | run metadata only |

\* `webhook` only in webhook-triggered runs, and in practice only inside `trigger.inputs`.

Evaluated vs inert sources:

| Source | Expressions |
|---|---|
| Definition files, workflow files | evaluated |
| `swamp behavior run --input/--input-file/--stdin` | evaluated (use `--literal-inputs` for untrusted text) |
| `swamp workflow run`/`resume` inputs | inert |
| Webhook and trigger payloads | inert (`trigger.inputs` expressions are evaluated) |
| Data read by `data.*`, step outputs, `forEach` items | inert |

Inert text stays literal and logs a warning. Text that arrives as data cannot complete an expression. A `${{ vault.get(...) }}` passed to `swamp behavior run --input` resolves with the operator's credentials, so pass untrusted text with `--literal-inputs`. https://swamp-club.com/manual/reference/cel-expressions#evaluated-and-inert-sources

## 12. CEL namespaces

| Name | Contents |
|---|---|
| `self` | `id`, `name`, `version`, `tags`, `globalArguments`; under `forEach` also `self.<item>` and `self._index` |
| `model` | Every behavior by name and UUID (no `behavior` namespace): `.input`, `.definition` (+`inputs` schema), `.resource.<spec>.<instance>.{attributes,tags,version}`, `.execution.{id,methodName,status,startedAt,completedAt,durationMs,error}` |
| `model.method(name, method[, inputs])` | Runs the method, returns parsed output (`command/shell`: `{exitCode, stdout, stderr, ...}`). In `guard`, assert `expr`/`message`, `task.inputs`. |
| `inputs` | Runtime inputs. `inputs["hyphenated-name"]`. |
| `env` | Process env, resolved at method-run time. Persisted to `.swamp/data/`; not for secrets. `SWAMP_API_KEY` and `SWAMP_OAUTH_CLIENT_SECRET` are hidden. Over serve, needs `write` on the behavior. |
| `vault` | `vault.get("<vault>", "<key>")`. Resolved before CEL, never written to output data. |
| `data` | Section 13. |
| `file` | `file.contents("<behavior>", "<spec>")` text or `null`. |
| `run` | `id`, `workflowId`, `workflowName`, `startedAt` (fixed per run), `tags`. Step expressions only. `workflowRunId` = `run.id`. |
| `steps` | `steps.<name>.status`, `steps.<name>.outputs.<field>`. No timestamps. |
| `webhook` | `body`, `headers` (lowercased, signature removed), `route`. |

Hyphenated names: `model.deploy-vpc.resource` is rewritten to `model["deploy-vpc"].resource`; write brackets when in doubt. `model.<name>.file.*` is deprecated; use `data.latest(b, n).path`.

`run.id` is a collision-safe key when the same workflow runs concurrently: `outputKey: "filtered-vms-${{ run.id }}"`.

## 13. Data functions

| Function | Returns |
|---|---|
| `data.latest(b, name)` | Latest record or `null`. `name` is the instance name, the second argument to `writeResource`, not the spec name; a spec name finds nothing, and the run-time error lists that spec's instance names (*tested*). Throws on ambiguity when `name` matches a shared `specName`. |
| `data.latest(b, name, ["dev"])` | Latest for a `vary` value list. |
| `data.version(b, name, n)` / `(b, name, vary, n)` | That version or `null`. |
| `data.listVersions(b, name[, vary])` | Version numbers ascending. |
| `data.findByTag(k, v)` | Latest records with the tag. |
| `data.findBySpec(b, spec)` | Records for that spec; inside a run, scoped to data from that run. |
| `data.query(pred[, select])` | Records or projected values. No sort. Searches all namespaces by default. |
| `data.lifecycleState(b)` | Lifecycle state or `null`. See `reference/lifecycles.md`. |

Record fields: `id`, `name`, `version`, `createdAt`, `attributes`, `tags`, `modelName`, `modelType`, `specName`, `dataType`, `contentType`, `lifetime`, `ownerType`, `streaming`, `size`, `content`, `path`.

`path` is the local file path of the stored content. Select `.path` rather than passing a whole record: `tablePath: ${{ data.latest('r-lab', 'table').path }}`. It is empty for ephemeral data, other-namespace records, `swamp data query` output and serve responses. List lookups do not download on lazy datastores. https://swamp-club.com/manual/reference/cel-expressions#path

Namespaces: `data.latest("infra:my-vpc", "result")`, wildcard `"*:my-vpc"` (fails if ambiguous). Point lookups default to the current namespace; `data.query` spans all; filter with `ns == "infra"` (`namespace` is a CEL keyword).

Deferred in a step's `task.inputs` and target: `data.query`, `data.findByTag`, `data.latest`, `data.version`, `data.listVersions`, `data.findBySpec`.

## 14. Null safety, operators, built-ins, clock, macros

`.` throws on `null`; `.?` returns `null`; `.orValue(x)` supplies a default.

```
data.latest("scanner", "result").?attributes.?findings.orValue([])
data.version("scanner", "result", 1).?attributes.?status.orValue("unknown")
```

| Scenario | Use |
|---|---|
| Step depends on another step's output in the same workflow | `.` (missing data is a bug; fail early) |
| Prior-cycle artifact that may not exist yet | `.?` |
| Optional cross-behavior reference | `.?` |

https://swamp-club.com/manual/reference/cel-expressions#when-to-use--vs-

Operators: `+ - * / %` (int and double mix freely; `+` concatenates strings, lists, bytes), comparisons, `&& || !`, `in` (list, map key), `?:`, `[]`. String containment is `.contains()`, not `in`.

Built-ins: `int uint double string bool bytes type dyn`, `size()`, string methods `contains startsWith endsWith matches lowerAscii upperAscii trim indexOf lastIndexOf substring split`, `list.join(sep)`, `timestamp("...")`, `duration("1h30m")` (units `ns us ms s m h`; no day unit: `duration("72h")`), timestamp getters with optional zone (`getHours("America/New_York")`; month 0-based), timestamp/duration arithmetic.

Clock: `now()`, `t.format(layout[, tz])`. Layout directives: `%Y %m %d %H %M %S %L %j %a %b %z %F %T %%`; anything else fails. Clock reads resolve when the step runs, again on each `--last-evaluated` replay, and stay unresolved in `swamp workflow evaluate`. Two steps can straddle midnight; use `timestamp(run.startedAt).format('%F')` for a value every step agrees on. Grant conditions and history filters refuse `now()`.

Macros: `has(x.f)`, `all`, `exists`, `exists_one`, `filter`, `map` (3-arg form filters then maps). The bound name is only in scope inside the macro.

Integer + string fails: `string(self._index) + "-x"`.

## 15. Data values in shell commands

A data value spliced into a `command/shell` `run` reaches the shell as one literal word via a generated env var `__SWAMP_IN_<n>`. https://swamp-club.com/manual/reference/cel-expressions#data-values-in-shell-commands

| Treated as data | Treated as authored |
|---|---|
| Workflow caller or webhook inputs, `--input` for a definition input, `--literal-inputs`, `data.*`, step outputs, `env.*` | Definition text, `self.*`, input equal to its schema default or a static `trigger.inputs` literal, `runModel` arguments, a method argument set whole with `--input 'run=...'` |

Refused with `shell_data_placement_refused`: data inside a quoted here-doc (`<<'EOF'`), shell arithmetic (`$(( ))`, `(( ))`, `$[ ]`, array subscripts, substring offsets), a `run` that is a single data value, an unknown shell, or a non-object `env`. To word-split or execute a value, put it in `env` and reference it:

```yaml
methods:
  execute:
    arguments:
      env:
        FLAGS: "${{ inputs.flags }}"
        SCRIPT: "${{ inputs.script }}"
      run: |
        deploy $FLAGS
        eval "$SCRIPT"
```

Placement does not stop a value in command position, in `[[ -eq ]]`/`let`/`declare -i`, or in `eval`/`sh -c` from acting as code. Validate such values first.

## 16. Foreign template syntax and `literal()`

Only `${{ }}` over a Swamp namespace (`model self inputs env vault data file workers`, and in workflows `run steps workflow webhook`) is an expression. `{{host.name}}`, `${HOME}`, `${{ github.sha }}` pass through with a validation warning. A typo like `${{ input.region }}` also passes through silently: read warnings.

Errors: `{{self.name}}` or `${self.x}` (dropped `$` or brace), `${{ my-vpc.VpcId }}` (missing `model.`), unparseable CEL. Colliding vendor syntax (`{{env.name}}`, `{{workflow.name}}`, `${data.aws_ami.ubuntu.id}`, `${{ steps.x }}`) needs wrapping:

```yaml
PRIVATE_IP: "${{ literal('${self.private_ip}') }}"
DD_TAG: "${{ literal('{{env.name}}') }}"
```

Or the type declares the field `.meta({ foreignTemplate: true })` (as `command/shell` `run` does). https://swamp-club.com/manual/reference/cel-expressions#other-services-template-syntax

## 17. Inspecting activity: audit, summarise, run history

Which tool answers which question (https://swamp-club.com/manual/explanation/the-audit-system):

| Question | Tool |
|---|---|
| What was attempted (commands, incl. direct `aws`/`kubectl` via hooks)? | `swamp audit` |
| Who touched which secret? | vault audit trail, `.swamp/audit/vault-audit-YYYY-MM-DD.jsonl` |
| What did a method produce? | `swamp behavior history` |
| How did each workflow step end? | `swamp workflow history` |
| What is running now? | `swamp run history --active` |
| Overview of a time window | `swamp summarise` |

```bash
swamp audit [--hours 24] [--all] [--session <id>] [--include-diagnostic] [--server <url>]
swamp doctor audit                 # hook installed and recording
swamp audit install --user         # Claude Code user-level hook; repo below git root or sessions started above it
swamp summarise [--since 7d] [--limit 10] [--server <url>]
```

- Audit records commands, not outcomes (no exit codes or output). Command log: `.swamp/audit/commands-YYYY-MM-DD.jsonl`. Hooks are per tool: `swamp repo init --tool <tool>`.
- An empty timeline usually means the account check is blocking the hook; run `swamp auth whoami`.
- `swamp audit --server` needs `admin` on `access:audit`.
- The user-level hook starts Swamp on every Bash/PowerShell call in every project, about 0.45 s each.

https://swamp-club.com/manual/how-to/use-the-audit-timeline, https://swamp-club.com/manual/how-to/inspect-repo-activity

## 18. Common mistakes

| Mistake | Fix |
|---|---|
| `swamp data get` in new scripts | Deprecated. `swamp data query '... && isLatest' --single --json --select content`. |
| `data.behaviorName` in a query predicate | Fields are top-level: `behaviorName == "x"`. |
| `.?` everywhere | Use `.` when the data must exist so a broken contract fails loudly. `.?` only for genuinely optional data. |
| Secret through `env.*` | Persisted and unredacted. Use `vault.get()` or a sensitive output. |
| Expecting `garbageCollection.retention` to clean data | It does not. Data needs the opt-in `data` key, which also deletes `infinite` data of idle behaviors. |
| `data:` retention on a repo whose data records provisioned state | A behavior idle past the cutoff loses its data and `data.latest()` returns nothing. Only for reproducible data. |
| Ephemeral output for an expensive step | A crash loses it and the run restarts. Use `workflow`. |
| Large intermediate data as ephemeral | 512 MB budget; raise `SWAMP_EPHEMERAL_BUDGET` or use `workflow`/a short duration. |
| Two specs writing one data name | Reads by name and by spec disagree. One data name per spec. |
| `vary` values with `:` | Not portable to Windows. Join with `-`. |
| Renaming data while producers still write the old name | The producer overwrites the forward reference. Update producers first. |
| `swamp data prune` in automation | Irreversible and guesses orphanhood. Dry-run and confirm. |
| `"text" in s` for substring | Use `s.contains("text")`. |
| `duration("3d")` | No day unit. `duration("72h")`. |
| `now()` in several steps for one date | Each read is its own instant. `timestamp(run.startedAt)`. |
| `${{ input.region }}` | Typo passes through as literal text with only a warning. It is `inputs`. |
| Data spliced into `$(( ))` or `<<'EOF'` in `run` | Refused. Pass via `env` and validate. |
| Passing a whole `data.latest()` record as an input | Select the field you need, e.g. `.path` or `.attributes.x`. |
| Tag filter on a sensitive value | Tags hold a `sensitive-<vault>.<key>` placeholder; it never matches. |
