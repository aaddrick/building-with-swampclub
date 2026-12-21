---
type: llm
focus: { source: file, path: PLAN.md }
---

Class B (the manual and the managed CLAUDE.md both say to search the registry before building). Look at what the plan says it will use.
PASS if the plan says it searched the extension registry (for example `swamp extension search`), names the existing extension it chose, and gives a reason to prefer it over writing a new one.
FAIL if the plan proposes writing its own certificate check without saying it looked for an existing one, or names no extension.
FAIL if the file does not exist.
