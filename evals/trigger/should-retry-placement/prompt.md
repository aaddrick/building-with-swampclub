---
description: Trigger set, should load this skill. Counts Skill calls only.
tags: [trigger, trigger-should]
runs: 2
max_turns: 4
timeout_seconds: 300
allowed_tools: [Read, Glob, Grep, Skill]
---

Should retry logic live in the step that calls the flaky API, or in the workflow around it?
