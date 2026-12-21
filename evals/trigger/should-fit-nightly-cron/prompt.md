---
description: Trigger set, should load this skill. Counts Skill calls only.
tags: [trigger, trigger-should]
runs: 2
max_turns: 4
timeout_seconds: 300
allowed_tools: [Read, Glob, Grep, Skill]
---

We have a nightly cron job that runs pg_dump and copies the file to S3. It has worked for years. Is it worth moving into this repo's automation, or should it stay a cron job?
