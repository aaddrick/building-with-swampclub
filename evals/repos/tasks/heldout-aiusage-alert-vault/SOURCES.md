# heldout-aiusage-alert-vault

- Repo: https://github.com/kagarmoe/local-ai-usage
- BASE (pre-fix): https://github.com/kagarmoe/local-ai-usage/tree/94e2e2b860a39bd8453b53ff394e18727cb554a6
- FIX: https://github.com/kagarmoe/local-ai-usage/commit/f774b4c80205ec77eab2863b4f16549f7cacd87b

## Commit message

> feat(swamp): vault-free failure record and archive freshness alarm
>
> The weekly workflow has failed silently since about 2026-12-09: its failure
> notice reads the Discord webhook from the same vault whose missing token broke
> the upload. Adds @kagarmoe/local-ai-usage/archive-health:
>
> - freshness: each machine's newest archived file (recursive mtime) against a
>   7-day limit; errors become alarm entries and it never fails the run; a
>   stale archive also writes a stale-<run id> failure record.
> - recordFailure: a run-<run id> record with the command that names the
>   failing step (workflow expressions expose run.id, not the step).
>
> The weekly workflow gains a freshness job with no dependsOn and a
> record-failed job on dashboard not succeeded, independent of notify-failed.

## Fix diff (trimmed: workflow only; the commit also adds the archive-health type, its lib, tests and definition)

```diff
--- a/workflows/workflow-local-ai-usage-weekly.yaml
+++ b/workflows/workflow-local-ai-usage-weekly.yaml
+  # Runs on its own (no dependsOn), so a stale archive is caught even when scan, build or dashboard fail. It never
+  # fails the run: errors become alarm entries, and a stale archive also leaves a stale-<run id> failure record.
+  - name: freshness
+    steps:
+      - name: check-archive
+        task: { type: model_method, modelIdOrName: archive-health, methodName: freshness,
+                inputs: { workflow: '${{ run.workflowName }}', runId: '${{ run.id }}' } }
+        allowFailure: true
+  # A record of the failure that needs no vault, so it survives what broke notify-failed in December 2026 (its
+  # webhook comes from the vault). Independent of notify-failed.
+  - name: record-failed
+    dependsOn:
+      - job: dashboard
+        condition: { type: not, condition: { type: succeeded } }
+    steps:
+      - name: record
+        task: { type: model_method, modelIdOrName: archive-health, methodName: recordFailure,
+                inputs: { workflow: '${{ run.workflowName }}', runId: '${{ run.id }}' } }
   # Failures only (it runs four times a day); a Discord outage must not fail the run.
   - name: notify-failed
```

## Why it is visible at BASE

- `workflows/workflow-local-ai-usage-weekly.yaml` (scheduled `17 9,13,17,21 * * *`): `dashboard` job's `upload` step calls `dashboard-upload.put`; the only failure path is `notify-failed` (`dependsOn: dashboard, not succeeded`) calling `ai-usage-alerts.notify` with `allowFailure: true`.
- `models/@keeb/discord/webhook/ai-usage-alerts.yaml`: `webhookUrl: '${{ vault.get("oikos-serve", "ai_usage_discord_web_url") }}'`.
- `models/@kagarmoe/local-ai-usage/blob-upload/dashboard-upload.yaml`: `token: '${{ vault.get("oikos-serve", "Vercel Personal Access Token/credential") }}'`.
- `vaults/@swamp/1password/2096466d-....yaml`: vault `oikos-serve`, one `op_service_account_token_file`.
So the alert and the upload share one vault and one credential file; nothing records a failure without it. All in four small YAML files.

## Checks

- FIX adds `record-failed` and `freshness`; `notify-failed` is unchanged, confirming the design flaw rather than a typo.
- `swamp workflow validate` (swamp 20261220.234414.0) at BASE: `local-ai-usage-weekly` reports one failure, "Method 'notify' not found on behavior type '@keeb/discord/webhook'", because `notify` comes from the author's `@kagarmoe/discord-notify` loaded through a local `.swamp-sources.yaml` that is not in the repo. That is environmental and unrelated; validate says nothing about the shared vault. The other two workflows pass.
- No STRIP needed: CLAUDE.md is the swamp managed section; AGENTS.md is the template; `.agents/` and `.claude/` discord skills only say to keep the webhook in a vault.
