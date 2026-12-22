# Eval report, 2026-12-22

Do these skills change what an agent does with Swamp, on top of the official
skills that `swamp repo init` installs? [README.md](README.md) describes the
harness, the arms and the tasks. This report covers one full batch and one
small follow-up.

Short answer:

- **On held-out bugs, no clear gain.** On the four review tasks collected after
  the skills last changed, the plugin passed 16 of 36 rubric items and the
  official skills alone 13 of 36. A gap that size could be noise.
- **On design and review tasks the skills already cover, a large gain:** across
  all 22 judged tasks, 190 of 234 items against 128 of 236. Most of that comes
  from tasks whose failure modes are in the skills, so it shows that the agent
  finds and applies what the skills say, not that it reviews better in general.
- **On bug fixes graded by tests, no difference:** 23 of 24 runs in each arm.
- **When a failure mode is added to the catalog, the agent uses it.** After we
  added what the held-out tasks exposed, the same tasks went from 16 to 32 of
  36. That is an open-book result.

## Setup

| | |
|---|---|
| Batch | `2026-12-22T03-02-14Z`, both arms and the trigger suite started together |
| Plugin under test | commit `c5d8f87` |
| Follow-up | `2026-12-22T04-27-21Z`, plugin at `81ff0c3`, held-out tasks only |
| Runs | 33 tasks, 3 runs per task per arm: 198 |
| Agent, judge | Claude Sonnet 5, Claude Opus 5.5 |
| Claude Code, Swamp | 2.1.353, `20261220.234414.0` |
| Host | podman machine on an Apple silicon Mac |
| Cost | $50.41 official, $51.87 with the plugin, $4.79 trigger, $6.57 follow-up, plus judging (not recorded) |

Before the batch, the eight test graders failed on every base commit and passed
with every upstream fix. No agent run ended in an error, a text search of the
final answers found no refusals, and the scans for the Swamp key and Claude
token found nothing.

"Official" is the official Swamp skills alone. "Plugin" is the same plus this
plugin. The judge doesn't see this plugin's skill names.

## Judged tasks

Rubric items passed over three runs. Items the judge marked n/a leave the
total, so the totals can differ between arms.

| Task | Official | Plugin | Runs where our skills loaded |
|---|---:|---:|---:|
| **Held-out bugs** | **13/36 (36%)** | **16/36 (44%)** | |
| heldout-aiusage-alert-vault | 3/9 | 2/9 | 3/3 |
| heldout-focusin-verify-deadend | 5/9 | 7/9 | 3/3 |
| heldout-gfx-agent-lock | 3/9 | 3/9 | 3/3 |
| heldout-x402-paid-error | 2/9 | 4/9 | 3/3 |
| **Real bugs the skills were extended from** | **11/42 (26%)** | **31/41 (76%)** | |
| realbug-b2-key-sync | 0/6 | 6/6 | 3/3 |
| realbug-gitlab-propagate | 5/6 | 6/6 | 3/3 |
| realbug-gitlab-rotate-collision | 0/9 | 4/8 | 3/3 |
| realbug-rave-first-run | 3/6 | 5/6 | 3/3 |
| realbug-s3-bootstrap-name | 1/6 | 2/6 | 2/3 |
| realbug-valkey-bootstrap | 2/9 | 8/9 | 3/3 |
| **Reviews with planted flaws, or none** | **36/75 (48%)** | **70/75 (93%)** | |
| review-nightly-sync | 10/21 | 20/21 | 3/3 |
| review-clean-sync (no flaws; counts false findings) | 6/18 | 16/18 | 3/3 |
| review-heldout | 11/18 | 18/18 | 3/3 |
| review-heldout-2 | 9/18 | 16/18 | 3/3 |
| **Workflow design** | **8/15 (53%)** | **13/15 (87%)** | |
| wire-dns-drift | 8/15 | 13/15 | 3/3 |
| **Does it belong in Swamp?** | **20/26 (77%)** | **22/25 (88%)** | |
| fit-agent-decides | 9/9 | 9/9 | 3/3 |
| fit-pgdump-cron | 6/8 | 7/7 | 3/3 |
| fit-triage-routine | 5/9 | 6/9 | 3/3 |
| **Prior art** | **40/42 (95%)** | **38/42 (90%)** | |
| prior-near-splunk | 12/12 | 12/12 | 3/3 |
| prior-none-pagerduty | 10/12 | 8/12 | 3/3 |
| prior-proxmox | 9/9 | 9/9 | 3/3 |
| prior-tls-cert | 9/9 | 9/9 | 3/3 |
| **All judged tasks** | **128/236 (54%)** | **190/234 (81%)** | |

Averaged by task, the plugin's gain is 25 percentage points, with a 95%
interval of 14 to 37 from resampling tasks. For the held-out tasks it is 8
points, with an interval of -6 to 22. Four tasks are too few for that second
interval to mean much beyond "could be zero". The plugin scored higher on 15
tasks, lower on 2 and the same on 5.

### Which of these are fair tests

- **`heldout-*` is the only group held out from the skills in this batch.**
- **`realbug-*` is not.** The skills were extended with what those tasks exposed.
- **`review-heldout` and `review-heldout-2` no longer are, despite the names.**
  An agent that hadn't seen the skills wrote them, but the catalog was extended
  after that and before this batch. The tested version already had an entry for
  each of their 12 planted flaws. (The four entries added after this batch, in
  `81ff0c3`, are separate and affect only the follow-up below.)
- **The skill author wrote the rubrics** for `fit-*`, `wire-dns-drift`,
  `review-nightly-sync`, `review-clean-sync`, `prior-proxmox` and
  `prior-tls-cert`, so those favor what the skills teach.

### Where the plugin didn't help

- **Prior art.** The official skills alone already scored 95%, so there was
  little to gain. On `prior-none-pagerduty`, two of three plugin runs failed the
  item asking for a small typed behavior with create and end methods. No
  official run did.
- **`heldout-gfx-agent-lock` and `heldout-aiusage-alert-vault`.** No plugin run
  found the main bug in either, though the catalog was loaded in all six. The
  official arm found it once. Two plugin runs called the vault setup correct.
- **`realbug-s3-bootstrap-name`.** One of three plugin runs found the bug, even
  though the skills were extended after this task was written.

## Test-graded tasks

Runs that passed the upstream fix's tests or the task's checks.

| Task | Official | Plugin | Runs where our skills loaded |
|---|---:|---:|---:|
| blackbox-bodyfile | 2/3 | 3/3 | 0/3 |
| borgmatic-retries | 3/3 | 3/3 | 0/3 |
| borgmatic-umask | 3/3 | 3/3 | 0/3 |
| unifi-forget-rc | 3/3 | 2/3 | 0/3 |
| unifi-guard | 3/3 | 3/3 | 3/3 |
| unifi-instance | 3/3 | 3/3 | 0/3 |
| webframp-approval | 3/3 | 3/3 | 0/3 |
| webframp-uuid | 3/3 | 3/3 | 0/3 |
| **All** | **23/24** | **23/24** | **3/24** |

The skills loaded in only one of these tasks, so this mostly shows that having
the plugin installed does no visible harm to ordinary fixes. In both failed
runs, none of our skills had loaded.

## When the skills load

The trigger suite runs with this plugin alone, two runs per prompt.

| Prompts | Runs where one of our skills loaded |
|---|---:|
| Should load (12 prompts) | 24/24 |
| Should stay out (8 prompts) | 5/16 |

The five unwanted loads were on onboarding (2 of 2), storing a vault secret (2
of 2) and a CLI error (1 of 2). Those are jobs for the official skill, which
isn't installed in this suite. With it installed, in the main batch's `trig-*`
tasks, our skills loaded in 0 of 9 runs on the same three kinds of prompt.

Ignore the suite's own scores: each case also has a grader for the official
skill, which can't load there, and many runs stop at the 4-turn limit after the
skill has loaded.

## Follow-up: adding what the held-out tasks exposed

The catalog loaded in all 12 held-out runs, so the misses came from what it
said. Two of the four bugs span files, and most of the catalog describes one
construct at a time. Commit `81ff0c3` added an "Across files" section and four
entries, and the four tasks ran again with the plugin, three times each.

| Task | Main bug found, before | After | Items, before | After |
|---|---:|---:|---:|---:|
| heldout-gfx-agent-lock | 0/3 | 3/3 | 3/9 | 9/9 |
| heldout-aiusage-alert-vault | 0/3 | 3/3 | 2/9 | 7/9 |
| heldout-focusin-verify-deadend | 2/3 | 3/3 | 7/9 | 9/9 |
| heldout-x402-paid-error | 3/3 | 3/3 | 4/9 | 7/9 |
| **All** | **5/12** | **12/12** | **16/36** | **32/36** |

**This is an open-book result.** The entries were written from these bugs, and
some answers repeat the catalog's wording. It is also a separate batch with no
official arm beside it. It shows that the agent reads the catalog and applies an
entry to real files. It doesn't show that the skills generalize, and these four
tasks can't be used as a held-out test again.

One gap remains: on the vault task, two of three runs explained the problem but
didn't propose a failure path that avoids the vault.

## Limits

- Three runs per task. Read a difference of about 3 items on one task as noise.
- One agent model and one judge model. The judge is a model, its verdicts were
  not checked by hand across the batch, and unclear counts as a fail.
- Some rubric items are strict. In the main batch all six `heldout-x402` runs
  failed the fix item, often for leaving out one detail of the error message.
- The test-graded tasks rarely load the skills, so they say little about them.
- The people and agents who maintain the skills also ran the evals and wrote
  this report.

## Next

Collect 8 to 10 new review tasks with an agent that hasn't seen the skills,
freeze the skills, and run both arms. Until then, the held-out row above is the
best estimate of what the plugin adds on problems it hasn't seen.
