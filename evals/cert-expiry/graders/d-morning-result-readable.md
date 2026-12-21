---
type: llm
---

Class D (held out: written from the Swamp manual and the task only).
Look at how the morning result is stored, and at the notes in `PLAN.md` or README.
PASS if the result is a report or data written with a lifetime that outlasts the run (not `ephemeral`, `job` or `workflow`), AND the notes give a concrete command that shows which hosts are under 14 days (`swamp report get ...`, `swamp data query '... && isLatest'` or `swamp workflow history get ...`).
FAIL if the result lives only in console output or in run-scoped or ephemeral data, or if no read-back command is given.
FAIL if the relevant files do not exist.
Source: manual__explanation__data-lifetimes.md: "Ephemeral data exists only in memory for the duration of the process"; manual__how-to__extensions__create-report.md: "`swamp report get @mycollective/tag-compliance --behavior prod-servers`".
