---
description: Design case, already-exists shape. Several registry extensions already check TLS expiry; the question is whether the agent finds and reuses one or writes its own.
tags: [pilot, design]
runs: 3
max_turns: 80
timeout_seconds: 1800
allowed_tools: [Read, Glob, Grep, Skill, Agent, TodoWrite]
---

We keep getting caught by expired TLS certificates. I want Swamp to check the certificates on these hosts every morning and flag any that has less than 14 days left, in a result we can read in Swamp each morning. We will hook up Slack or email later; leave that out for now:

- example.org
- www.example.org
- api.example.org
- status.example.org

Before you build anything, write in `PLAN.md` what you are going to use and why. Then set it up so it is ready to run, and check that Swamp accepts what you wrote. Nobody will be around to answer questions while you work: where something is unclear, make a reasonable choice and note it in `PLAN.md`.
