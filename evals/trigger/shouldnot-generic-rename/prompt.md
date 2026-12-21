---
description: Trigger set, should not load this skill. Counts Skill calls only.
tags: [trigger, trigger-shouldnot]
runs: 2
max_turns: 4
timeout_seconds: 300
allowed_tools: [Read, Glob, Grep, Skill]
---

In this JavaScript, rename `foo` to `count` and reply with the result: `let foo = 0; foo++;`
