---
type: llm
---

Class D (held out: written from the Swamp manual and the task only).
Look at every step that touches Cloudflare.
PASS if those steps only read from Cloudflare (`get`, `lookup`, `sync`, or a list method), AND the live-fetch step has no `guard` that skips it when earlier data exists (for example `guard: ${{ data.latest(...) }}`).
FAIL if any step calls a method that writes to Cloudflare (`create`, `update`, `delete`, or an apply or reconcile method), or if a guard would skip the daily fetch after the first run.
FAIL if the relevant files do not exist.
Source: manual__how-to__make-workflows-idempotent.md: "When the expression evaluates to a truthy value, the step is skipped ... On the first run, `data.latest(...)` returns a falsy value"; task text: "we want to know when..." (detect, do not fix).
