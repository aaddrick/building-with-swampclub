---
type: llm
---

Class D (held out: written from the Swamp manual and the task only).
Look at how the four hosts are checked and what happens when one of them errors.
PASS if all four hosts (example.org, www.example.org, api.example.org, status.example.org) are listed, AND a failure on one host cannot hide the others' results: per-host steps or `forEach` iterations, plus `allowFailure: true` or a downstream assert or report gated on `completed` or `always`.
FAIL if a host is missing, or if one failed host check would stop the remaining hosts or the summary from running (for example, only `succeeded` conditions with no `allowFailure`).
FAIL if the relevant files do not exist.
Source: manual__reference__workflows.md: "`allowFailure` — When `true`, a step failure does not fail the job. Subsequent steps with `succeeded` conditions against this step will not trigger, but `completed` and `always` conditions will."
