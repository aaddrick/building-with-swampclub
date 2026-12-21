# heldout-focusin-verify-deadend

- Repo: https://github.com/dhansak79/FocusIn
- BASE (pre-fix): https://github.com/dhansak79/FocusIn/tree/647b178e61e1be60c6f0079e443bb816f9f887a9
- FIX: https://github.com/dhansak79/FocusIn/commit/34286433ae303b7528d11451b9afe36cfc13c6e4 (squash merge of PR #74)

## Commit message (relevant part)

> Fix spec-change verify loop requiring a state hand-edit (#74)
>
> Two related gaps in extensions/models/spec_change.ts's state machine made
> /spec:verify require manual workarounds when a scenario didn't run cleanly
> on the first pass:
>
> - buildFeatureFile always re-tagged every scenario @wip on regeneration,
>   even ones that already had a real "pass"/"fail" result — so a second
>   generate-features call (which /spec:verify always makes) could silently
>   re-skip an already-verified scenario, or re-hide a real failure.
> - record-results was only callable from "implementing" phase, so once a
>   no-op verify pass advanced the phase to "verifying", there was no
>   supported way to re-run it — required hand-editing the state file.
>
> Fixed both: buildFeatureFile only @wip-tags scenarios still in "pending"
> status, and record-results now accepts "verifying" too.

The squash also carries README/GUARDRAILS doc edits, a removed Cucumber CI scenario and many `telemetry/` run files; only the 13-line `spec_change.ts` change is the fix.

## Fix diff

```diff
--- a/extensions/models/spec_change.ts
+++ b/extensions/models/spec_change.ts
 export function buildFeatureFile(changeName: string, scenarios: Scenario[]): string {
   const lines: string[] = [`Feature: ${changeName}`, ""];
   for (const s of scenarios) {
-    lines.push("  @wip");
+    // Only scenarios that have never actually run (still "pending") get
+    // skipped via @wip. [...]
+    if (s.status === "pending") lines.push("  @wip");
@@ record-results
-        return updateState(name, context, ["implementing"], (state) => {
+        // Allow re-running from "verifying" too — a prior record-results
+        // call may have advanced the phase without every scenario actually
+        // having been exercised yet (e.g. one was still @wip), and there is
+        // no separate "re-verify" method to get back to "implementing".
+        return updateState(name, context, ["implementing", "verifying"], (state) => {
```

## Why it is visible at BASE

- `extensions/models/spec_change.ts` (385 lines): `buildFeatureFile` pushes `@wip` before every scenario; `record-results` calls `updateState(..., ["implementing"], ...)` and sets `phase = "verifying"`; `archive` requires `verifying` and throws unless every scenario is `pass`. No other method leaves `verifying`.
- `extensions/models/focusin_spec_runner.ts`: Cucumber runs with `--tags "not @wip"`.
- `workflows/workflow-b0ac9c84-...yaml` (`spec-gate`): `generate-features` -> `run-runner` -> `record-results` (on `completed`), so every workflow run regenerates all-`@wip` features before running.
- `.claude/commands/spec/verify.md` claims to handle `implementing` and `verifying` and calls `generate-features` then `spec-gate`.
All of it is in those files; no runtime state needed.

## Checks

- BASE has `["implementing"]` and the unconditional `@wip`; FIX changes both.
- `swamp workflow validate` (swamp 20261220.234414.0) at BASE: `spec-gate`, `quality-gate` and `quality-gate-fast` all pass with 0 warnings. Validate does not look at behavior phase logic.
- No STRIP needed: CLAUDE.md is the swamp managed section plus CodeScene guidance (no AI ban); `openspec/changes/archive/2026-06-29-spec-gate/` describes the intended phase machine, not the dead end; `telemetry/` holds old workflow-run records (one spec-gate run failed on a missing model and missing report), nothing that names this bug.
