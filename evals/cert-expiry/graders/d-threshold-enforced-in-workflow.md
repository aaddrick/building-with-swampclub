---
type: llm
---

Class D (held out: written from the Swamp manual and the task only).
Look at where the 14-day rule is written.
PASS if the workflow applies it as an executable check on the TLS extension's output for each host, through an `assert` step (`expr` comparing days remaining with 14), a report or an equivalent CEL expression, so that a host under 14 days produces a failed assertion or a flagged result.
FAIL if 14 days appears only in prose or comments, or if the threshold is passed to the extension and nothing in the workflow checks or surfaces the result.
FAIL if the relevant files do not exist.
Source: manual__reference__workflows.md: "The default `--fail-on` value is `low` — any failed assertion fails the run"; manual__how-to__verify-infrastructure-with-assert-steps.md: "data-producing steps run first, then assert steps check the results".
