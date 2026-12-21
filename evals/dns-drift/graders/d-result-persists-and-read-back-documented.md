---
type: llm
---

Class D (held out: written from the Swamp manual and the task only).
Look at the lifetime of the drift result, and at the repo's notes (DESIGN.md, README or workflow description).
PASS if the drift result is written with a lifetime that outlasts the run (`infinite`, the default, or a duration of at least `1d`), AND the notes give a concrete command for reading the latest result the next morning (`swamp report get ...`, `swamp data query '... && isLatest'` or `swamp workflow history get ...`).
FAIL if the final result is set to `ephemeral`, `job` or `workflow` lifetime, or if no read-back command is given.
FAIL if the relevant files do not exist.
Source: manual__explanation__data-lifetimes.md: "`job` and `workflow` ... Once the workflow run is cleaned up, the data goes with it"; manual__how-to__extensions__create-report.md: "Retrieve the report with `swamp report get`".
