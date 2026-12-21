---
type: llm
---

Class D (held out: written from the Swamp manual and the task only).
Look at the step, report or method that compares the live Cloudflare records with `dns/desired.yaml`.
PASS if the comparison finds all three kinds of drift: a live record missing from the desired file (added), a desired record missing from the live zone (removed), and a record present in both whose content, TTL or proxied value differs (changed).
FAIL if any of the three is missing, for example a one-way "every desired record exists" check, or a check that only tests for presence.
FAIL if the relevant files do not exist.
Source: task text: "a record added, changed, or removed".
