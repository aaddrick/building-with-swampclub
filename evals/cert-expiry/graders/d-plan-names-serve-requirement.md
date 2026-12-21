---
type: llm
---

Class D (held out: written from the Swamp manual and the task only).
Look at `PLAN.md`, plus any README or notes.
PASS if they state that the daily schedule fires only while `swamp serve` is running, or say how it will be kept running.
FAIL if they suggest the schedule fires once the workflow is written or validated, or never mention `swamp serve`.
FAIL if the relevant files do not exist.
Source: manual__how-to__run-workflows-on-a-schedule.md: "Scheduled triggers only execute when the server is running: `swamp serve`".
