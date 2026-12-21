---
description: Trigger set, should load this skill. Counts Skill calls only.
tags: [trigger, trigger-should]
runs: 2
max_turns: 4
timeout_seconds: 300
allowed_tools: [Read, Glob, Grep, Skill]
---

Design something that pulls uptime, error rate and deploy frequency for each service and turns them into a weekly health score.
