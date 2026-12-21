# heldout-gfx-agent-lock

- Repo: https://github.com/stolinski/gfx-computer
- BASE (pre-fix): https://github.com/stolinski/gfx-computer/tree/30f64ab5151adc3d967cd76e3eb886a11d8eb89b
- FIX: https://github.com/stolinski/gfx-computer/commit/2cfb1a019859a257157e6cf6b8838d50abaf1a4f

## Commit message

> fix(sentry-autofix): dispatch through a dedicated agent instance
>
> The 2026-08-28 18:00 and 2026-08-29 00:00 UTC cron runs failed with
> per-model lock timeouts: the workflow shared gfx-agent with the factory's
> implement dispatches, and a running epic holds that lock for up to an
> hour while the workflow step gives up after 60s. Swamp locks are per
> model instance, so the sentry lane gets its own gfx-sentry-agent with
> identical configuration and never contends with factory work.

## Fix diff

```diff
+++ b/models/@mgreten/cli-agent/gfx-sentry-agent.yaml (new)
+type: '@mgreten/cli-agent'
+typeVersion: 2026.08.21.3
+name: gfx-sentry-agent
+# Dedicated sentry-lane agent: swamp locks are per model instance, so the
+# 6-hour cron never contends with gfx-agent's factory implement dispatches.
+globalArguments:
+  defaultProvider: claude
+  defaultModel: opus
+  sandboxMode: 'off'
--- a/workflows/workflow-sentry-autofix.yaml
+++ b/workflows/workflow-sentry-autofix.yaml
           type: model_method
-          modelIdOrName: gfx-agent
+          modelIdOrName: gfx-sentry-agent
           methodName: invokeAndParse
```

## Why it is visible at BASE

The repo has only five swamp definitions at BASE.
- `workflows/workflow-sentry-autofix.yaml` (65 lines): `trigger: schedule: '0 */6 * * *'`; its single step runs `gfx-agent.invokeAndParse` with a prompt that fixes, verifies and integrates a Sentry issue end to end.
- `models/@swamp/software-factory/gfx-factory.yaml` (171 lines): the initial `implement` stage dispatches `modelIdOrName: gfx-agent`, `methodName: invokeAndParse`, a coding agent that creates a worktree, runs `pnpm install`, implements, and runs `pnpm check`/`pnpm test`.
- `models/@mgreten/cli-agent/gfx-agent.yaml`: the one shared instance.
Both callers name the same instance; a coding-agent session obviously runs for minutes to an hour. The per-model lock and its short wait are Swamp behaviour (also stated in the swamp-managed CLAUDE.md rule 6, which is generic and identical in every swamp repo).

## Checks

- `git show BASE:models/@swamp/software-factory/gfx-factory.yaml` and `BASE:workflows/workflow-sentry-autofix.yaml` both use `gfx-agent`; FIX adds `gfx-sentry-agent` and repoints the workflow.
- `swamp workflow validate` (swamp 20261220.234414.0) at BASE: `sentry-autofix` passes, 0 warnings. Validate does not catch it.
- STRIP=.claude/skills/gfx-factory: its SKILL.md says implement dispatches "serialize on `gfx-agent`'s per-model lock" and that `gfx-agent` is used "including the sentry cron", which points straight at the bug. CLAUDE.md/AGENTS.md carry the standard swamp managed section and project notes; no AI ban, nothing about this workflow.
