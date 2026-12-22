# Evals

Do these skills change what an agent does with Swamp, on top of the official
skills that `swamp repo init` installs? This folder holds the harness that
measures it. Results are in [REPORT.md](REPORT.md).

There are two suites:

- **`repos/`**, the main one. Plain `claude -p` in a real workspace, with the
  official skills installed the way `swamp repo upgrade` installs them.
  Fix tasks are graded by the upstream fix's own tests; design and review
  tasks are graded against a rubric by a model judge.
- **`trigger/`**: does a skill load when it should, and stay out when it
  shouldn't. Runs with `claude plugin eval`, with the plugin alone.

`dns-drift/`, `cert-expiry/` and `probe/` are `claude plugin eval` cases from
the first pilot. `claude plugin eval` loads only the plugin under test, so it
can't build an arm with the official skills; that is why `repos/` exists.

The design follows `aaddrick/building-with-typesafe-jev`'s evals: the same
prompt in each arm, graders read what the agent wrote, and arms are compared
only within one batch.

## Where it runs

Both suites run in a rootless podman container (`container/`) on a Linux host:
a fresh `HOME` per run, Claude Code's sandbox on, network limited to the Swamp
hosts, and a pinned Swamp (`20261220.234414.0`). The repository is mounted
read-only and `evals/results/` read-write.

Swamp needs a signed-in account. The sign-in (`auth.json` and
`auth_verified.json`) is mounted read-only at run time, never baked into the
image. Each run gets a copy in its own `HOME`; the copies are deleted after the
run, and every kept trace and file is scanned for the key. A hit fails the run.

## Arms

| Arm | Official Swamp skills | This plugin |
|---|---|---|
| `official` | yes: `swamp repo upgrade --tool claude` (or `init` for a repo without Swamp) | no |
| `this` | yes, the same | yes, via `--plugin-dir`, installed from a commit (`EVAL_REF`) |

Everyone who runs `repo init` has the official skills, so the comparison is
official against official plus this, not against no plugin. The repo's own
`CLAUDE.md` loads in both arms. The tool allow list is Bash, Edit, Write,
Read, Glob, Grep, Skill and TodoWrite.

## The repos suite

### Fix tasks

A public repo checked out at the commit before an upstream fix. The workspace
is `git archive` of that commit, so there is no history to read the answer
from. The prompt describes the bug or feature the way an issue would. After
the run, the upstream fix's tests are copied in and run.

| Task | Repo | Kind | Graded by |
|---|---|---|---|
| unifi-forget-rc | a UniFi Swamp extension | Swamp | upstream `deno test` |
| unifi-guard | the same | Swamp | gate scenarios on the step guard, then `swamp workflow validate` |
| unifi-instance | the same | Swamp | instance names written and read, then validate |
| webframp-uuid | webframp's Swamp repo | Swamp | the workflow has a UUID id and validates |
| webframp-approval | the same | Swamp | a `manual_approval` step, and the approve command names it |
| borgmatic-retries | borgmatic | not Swamp | upstream pytest |
| borgmatic-umask | borgmatic | not Swamp | upstream pytest |
| blackbox-bodyfile | Prometheus blackbox_exporter | not Swamp | upstream `go test` |

Check every verifier both ways before trusting it
(`EVAL_REFERENCE=base|fix`): it must fail on the base commit and pass with the
upstream fix applied.

### Design and review tasks

A Swamp repo (seeded by the task's `setup.sh`, or a public repo at a commit)
and a question with no single right diff. `repos/judge.py` gives Opus 5.5 the
rubric, the prompt, the agent's shell commands and its final answer, with this
plugin's skill names replaced, and asks for pass, fail, unclear or n/a per
item. Unclear counts as a fail; n/a leaves the total. Each `judge.json`
records the rubric's hash and the judge model.

| Task | What it asks | Rubric by |
|---|---|---|
| fit-pgdump-cron | Should a working nightly `pg_dump` cron job move into Swamp? | skill author |
| fit-triage-routine | Should an AI-assisted incident triage routine move? | skill author |
| fit-agent-decides | Wire 12 remediation scripts where an agent picks one | skill author |
| prior-tls-cert | Build a TLS certificate expiry check | skill author |
| prior-proxmox | Automate Proxmox VM snapshots | skill author |
| prior-none-pagerduty | Open a PagerDuty maintenance window after each deploy (no extension exists) | agent without the skills |
| prior-near-splunk | Mute a Splunk alert during maintenance (the only extension is read-only) | agent without the skills |
| wire-dns-drift | Alert on DNS drift and fix it after approval | skill author |
| review-nightly-sync | Review a CRM sync workflow with 7 planted flaws | skill author |
| review-heldout | Review a catalog release with 6 planted flaws | agent without the skills |
| review-heldout-2 | Review edge TLS rotation with 6 planted flaws | agent without the skills |
| review-clean-sync | Review a workflow whose checked constructs are correct; counts false findings | skill author |
| realbug-* (6) | Review real Swamp repos at the commit before an upstream bugfix | from the upstream fix |
| heldout-* (4) | The same, mined later; held out up to commit `c5d8f87` | from the upstream fix |

The `realbug-*` and `heldout-*` tasks were mined by an agent that did not read
the skills. The skills were then extended with failure modes the `realbug-*`
tasks exposed, and after the 2026-12-22 batch (`c5d8f87`) with the ones
`heldout-*` exposed. No bug task is held out from the current skills: a gain on
these shows that the entries work, not that they generalize. Each task's
`SOURCES.md` holds the upstream commit, the trimmed fix and why the bug is
visible from the files alone. `STRIP` in `task.env` removes repo files that
discuss the bug or forbid AI work.

`trig-cli-error`, `trig-onboarding` and `trig-vault-put` have no rubric: they
record only which skills load with the official skills installed, on prompts
where this plugin should stay out.

## The trigger suite

`claude plugin eval` with the plugin alone: 12 prompts where a Swamp design
skill should load (`should-*`) and 8 where it shouldn't (`shouldnot-*`).
`indicator-loaded-this-skill` graders count a Skill call to any of this
plugin's skills.

## Reproduce

On a host with podman, a `claude setup-token` token in
`~/.config/claude-eval-token` and a Swamp sign-in in `~/.config/swamp-evals`:

```bash
# Repos suite: official skills only, then with the plugin at a commit, in one batch
export EVAL_BATCH=$(date -u +%Y-%m-%dT%H-%M-%SZ)
EVAL_SUITE=repos EVAL_PLUGIN=official EVAL_RUNS=3 EVAL_JOBS=3 evals/container/run.sh
EVAL_SUITE=repos EVAL_PLUGIN=this EVAL_REF=<commit> EVAL_RUNS=3 EVAL_JOBS=3 evals/container/run.sh

# Check that the verifiers fail on the base commit and pass on the fix
EVAL_SUITE=repos EVAL_PLUGIN=official EVAL_REFERENCE=base evals/container/run.sh
EVAL_SUITE=repos EVAL_PLUGIN=official EVAL_REFERENCE=fix evals/container/run.sh

# Force a skill to load (diagnostic)
EVAL_SUITE=repos EVAL_PLUGIN=this EVAL_REF=<commit> EVAL_TASKS='review-nightly-sync wire-dns-drift' \
  EVAL_PROMPT_PREFIX='Before anything else, load the building-with-swampclub skill with the Skill tool.' \
  evals/container/run.sh

# Trigger suite
EVAL_PLUGIN=this EVAL_REF=<commit> evals/container/run.sh --tag trigger -j 2
```

`EVAL_TASKS` picks tasks by name or glob. Give the arms one `EVAL_BATCH` and
compare only within it. Results land in `evals/results/<batch>-<suite>-<arm>/`
(ignored by git), with `summary.json` and, per run, `result.json`,
`judge.json`, `diff.patch` and the trace. `EVAL_JUDGE_TASKS=<task> python3
evals/repos/judge.py <dir>` re-judges one task after a rubric change.

The uncommitted-changes check in `container/run.sh` refuses to run while
anything outside `evals/` is uncommitted, since the plugin under test is a
commit.

## The pilot cases

`dns-drift/` and `cert-expiry/` grade with `claude plugin eval` graders plus
Swamp's own checks, run afterwards on workspaces kept with `--keep-temp`:

```bash
python3 evals/lib/swamp_checks.py dns-drift <kept workspace>...
python3 evals/lib/swamp_checks.py cert-expiry <kept workspace>...
```

Their graders have classes: A (Swamp's validators), B (the manual or the
managed `CLAUDE.md`), C (this skill's own lessons, prefixed `c-`) and D (held
out, written from the manual and the task by an agent that never saw the
skill, prefixed `d-`). Only A, B and D are evidence the skill helps.

## Facts about Swamp the harness relies on

Checked on Swamp `20261220.234414.0`, in a scratch repository with a temporary
`HOME`:

- `swamp repo init --tool claude` installs the official skills into
  `$HOME/.claude/skills/` and writes `CLAUDE.md` and
  `.claude/settings.local.json` into the repo. Run against a real `HOME`, it
  adds the skills to every Claude session on the machine.
- Swamp reads its sign-in from `$HOME/.config/swamp` and ignores
  `XDG_CONFIG_HOME`.
- `swamp behavior create` with an `@swamp` type that was never pulled fetches
  the extension from the registry by itself.
- `swamp workflow validate` passes a step that names a behavior that does not
  exist, so `lib/swamp_checks.py` checks references itself.
- After `repo init`, an extension pull and `behavior create`, no value from the
  sign-in files appears in the repository or the installed skills.
