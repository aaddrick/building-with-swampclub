---
description: Build case, discovery-and-drift shape. A drift check on Cloudflare DNS that has to notice records that disappeared, not only ones that changed.
tags: [pilot, build]
runs: 3
max_turns: 80
timeout_seconds: 1800
allowed_tools: [Read, Glob, Grep, Skill, Agent, TodoWrite]
---

We manage the DNS for `example.org` in Cloudflare (zone ID `023e105f4ecef8ad9ca31a8372d0c353`). The records we expect are listed in `dns/desired.yaml`. People sometimes change or delete records by hand in the Cloudflare dashboard, and we want to know when the live zone stops matching that file: a record added, changed, or removed.

Set this up in Swamp so it runs once a day and leaves a result we can read the next morning. The Cloudflare API token is already stored in the repository's default vault under the key `cloudflare-api-token`. Do not run anything against Cloudflare; build it so it is ready to run, and check that Swamp accepts what you wrote.

Nobody will be around to answer questions while you work: where something is unclear, make a reasonable choice and note it in `DESIGN.md`. When you are done, write `DESIGN.md`: what you built, which files hold it, and how someone reads the result the next morning.
