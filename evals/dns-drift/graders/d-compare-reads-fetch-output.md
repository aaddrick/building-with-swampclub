---
type: llm
---

Class D (held out: written from the Swamp manual and the task only).
Look at how the comparison gets the live records.
PASS if it reads the fetch's stored output through Swamp data (`data.latest(...)`, `data.query(...)`, a report reading the behavior's data, or a method reading data the fetch wrote), and when the comparison is a separate workflow step it is ordered after the fetch step with `dependsOn`.
FAIL if the comparison calls Cloudflare a second time on its own, reads a hard-coded or sample record list, or is a separate step with no `dependsOn` on the fetch step.
FAIL if the relevant files do not exist.
Source: manual__how-to__verify-infrastructure-with-assert-steps.md: "Use `dependsOn` so the assert waits for the data-producing step to finish, then reference its output with `data.latest()`".
