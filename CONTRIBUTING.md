# Contributing to building-with-swampclub

Changes to building-with-swampclub start as GitHub issues and land through CI: the
maintainer makes the change on a branch, all checks go green, then it merges
into `main`. Nothing is pushed straight to `main`, and pull requests are not
accepted.

## Writing an issue

Say what's wrong and what's true instead. Leave the fix to whoever picks it up.

- **Title:** the problem, in plain words. "Skill says scheduled workflows
  never catch up", not "Fix schedules section".
- **What the skill says now:** the file and the sentence, or what your agent
  did after loading the skill.
- **What's true:** with a link to the source: a
  [manual](https://swamp-club.com/manual) page, `swamp help` output with
  `swamp version`, a registry page, or the extension's source.
- **Keep it short.** A few sentences is usually enough.
- **Don't solve it.** No proposed rewrite, section or diff.
- **One problem per issue.** Search open issues first and comment on a match
  instead of filing a duplicate.

Never paste an API key, a vault value, a serve token or private repository
content into an issue.

An illustrative example:

> **Skill tells the agent to read data with `swamp data get`**
>
> `reference/data-and-cel.md` uses `swamp data get <name>` to read the latest
> data.
>
> The manual marks it deprecated in favor of `swamp data query ... --single`:
> https://swamp-club.com/manual/reference/data

## Prior art

Missing projects and failures are issues too, in the same shape.

- **A project the library is missing:** the registry name or the repository,
  one sentence on what it automates, and any number its author reports. Leave
  the shape to the maintainer.
- **Something that didn't work:** what you tried, on which Swamp version, and
  what happened, with a link to the write-up if there is one.

## Checks

Needs python3.

```sh
python3 scripts/check_configs.py           # manifests, versions, skill frontmatter, file references, no leaked keys
python3 -m unittest discover -s tests -v   # README and installer tests
```

CI runs both on every push. When a push touches a manifest or the skill, CI
also installs the plugin into a scratch config for each supported agent and
checks that it finds the skill. A change merges only when all of it passes.

## Commits

Start the subject with the area, then say what changed:
`Prior art: add the outside-registry list`. Keep each commit to one change,
and put `Fixes #N` in the body when it closes an issue.
