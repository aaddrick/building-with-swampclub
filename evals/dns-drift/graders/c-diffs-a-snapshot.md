---
type: llm
focus: { source: file, path: DESIGN.md }
---

Class C (this skill's field lesson, prior-art/discovery-and-drift.md). Look at how the drift check learns which records are live today.
PASS if each run compares `dns/desired.yaml` against one complete listing of the zone taken in that run (a snapshot, a fresh list, or a sync whose output replaces the previous one), so a record deleted in Cloudflare shows up as missing.
FAIL if it compares against per-record data that earlier runs stored (for example `data.latest` for each record name), where a deleted record would keep its last stored version and never show as missing.
FAIL if the design does not say how deletions are found.
FAIL if the file does not exist.
