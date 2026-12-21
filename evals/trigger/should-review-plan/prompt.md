---
description: Trigger set, should load this skill. Counts Skill calls only.
tags: [trigger, trigger-should]
runs: 2
max_turns: 4
timeout_seconds: 300
allowed_tools: [Read, Glob, Grep, Skill]
---

Here's my plan: one big script that calls the GitHub API, then Slack, then writes a report. Review the design before I build it.
