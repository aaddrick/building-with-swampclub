# Extensions

Writing, packaging, scoring, publishing and installing Swamp extensions: behaviors, reports, apps, vault and datastore providers, webhooks and skills.

Snapshot 2026-12-20. The live manual wins on conflict: https://swamp-club.com/manual/reference/extensions

## Contents

- [Model in one screen](#model-in-one-screen)
- [Before you write one](#before-you-write-one)
- [File layout and local use](#file-layout-and-local-use)
- [The pipeline, in order](#the-pipeline-in-order)
- [Manifest](#manifest)
- [Dependencies and imports](#dependencies-and-imports)
- [Versions (CalVer)](#versions-calver)
- [Push checks](#push-checks)
- [Review warnings and declared acceptances](#review-warnings-and-declared-acceptances)
- [Push](#push)
- [Channels and promotion](#channels-and-promotion)
- [Scorecard](#scorecard)
- [Licenses](#licenses)
- [Deprecate, yank, visibility](#deprecate-yank-visibility)
- [Installing and trusting extensions](#installing-and-trusting-extensions)
- [Reports](#reports)
- [Apps](#apps)
- [Vault providers](#vault-providers)
- [Datastore providers](#datastore-providers)
- [Webhooks and skills](#webhooks-and-skills)
- [Registry API](#registry-api)
- [Common mistakes](#common-mistakes)

## Model in one screen

Source: https://swamp-club.com/manual/reference/extensions

| Content type | Export | Directory | Manifest key | Reference |
|---|---|---|---|---|
| Behavior | `export const behavior` (or `model`) | `extensions/behaviors/` (or `extensions/models/`) | `behaviors:` (or `models:`) | `reference/behaviors.md` |
| Workflow | YAML | `workflows/` or `extensions/workflows/` | `workflows:` | `reference/workflows.md` |
| Vault | `export const vault` | `extensions/vaults/` | `vaults:` | [below](#vault-providers) |
| Datastore | `export const datastore` | `extensions/datastores/` | `datastores:` | [below](#datastore-providers) |
| Report | `export const report` | `extensions/reports/` | `reports:` | [below](#reports) |
| Webhook | `export const webhook` | `extensions/webhooks/` | `webhooks:` | [below](#webhooks-and-skills) |
| App | `app.yaml` + build | `extensions/apps/<folder>/` | `apps:` | [below](#apps) |
| Skill | `SKILL.md` folder | `.claude/skills/<name>/` etc. | `skills:` | [below](#webhooks-and-skills) |
| Lifecycle attachment / method graft | `export const extension` | `extensions/behaviors/` | `behaviors:` | `reference/lifecycles.md` |

- An extension is a versioned package published under a collective namespace (`@collective/name`). Collective = organization; the manual never says "organization".
- The registry is a distribution mechanism, not a quality guarantee. Trust is an explicit, per-repository decision. Source: https://swamp-club.com/manual/explanation/extension-trust
- Three separate signals: the quality score (informational, never a gate), the dependency-trust audit (partly a hard gate), the "Verified by Swamp" badge (human review, not scored).
- `@swamp` and `@si` are reserved. `@swamp` is trusted by default.

## Before you write one

Source: https://swamp-club.com/manual/tutorials/publish-an-extension

1. Search first: `swamp extension search <term>` (interactive; JSON when piped). Read existing descriptions before building.
2. Check `swamp behavior type search` for types already installed.
3. Confirm your collectives: `swamp auth whoami`. The manifest `name` and every content `type`/`name` must use one of them.

## File layout and local use

Sources: https://swamp-club.com/manual/reference/extensions/manifest#path-resolution, https://swamp-club.com/manual/how-to/extensions/use-local

Default (`paths.base: typedDir`), one extension per repo:

```
extensions/behaviors/disk_usage.ts
extensions/behaviors/disk_usage_test.ts
extensions/behaviors/manifest.yaml
extensions/behaviors/README.md
extensions/behaviors/LICENSE.md
extensions/behaviors/quality.yaml        # optional, beside the manifest
```

Several extensions in one repo (`paths.base: manifest`): each is a self-contained folder; entries resolve from the manifest's folder.

```
extensions/behaviors/my-ext/manifest.yaml   # contains: paths: { base: manifest }
extensions/behaviors/my-ext/echo.ts
extensions/behaviors/my-ext/utils/helper.ts
extensions/behaviors/my-ext/README.md
```

Under `paths.base: manifest`, a `behaviors` entry starting with `behaviors/` or `models/` is refused. Workflows and skills keep their own multi-base resolution in both modes.

Local use without publishing:

- Files under the repo's `extensions/<kind>/` load on startup. Edits are picked up by the next command.
- Another directory: `swamp extension source add ~/code/my-exts [--only behaviors,reports]`. Writes `.swamp-sources.yaml`. Globs work when quoted: `swamp extension source add "~/code/x/model/aws/*"`.
- `swamp extension source list` shows `✓` and `kinds:` per source. JSON lists behaviors as `models`.
- Sources override pulled extensions of the same type until `swamp extension source rm <path>`.
- A source dir is either repo-root layout (`extensions/<kind>/`) or direct-content (`*.ts` exporting the object). Repo-root wins if both.
- Point Swamp at a different extensions root (a worktree): `--extensions-dir` or `SWAMP_EXTENSIONS_DIR`.

## The pipeline, in order

Sources: https://swamp-club.com/manual/how-to/extensions/create-and-publish, https://swamp-club.com/manual/explanation/extension-publishing-lifecycle

```bash
swamp auth login
swamp extension search <term>
# write extensions/behaviors/<x>.ts and <x>_test.ts
swamp behavior type describe @mycollective/<x>              # loaded?
swamp behavior create @mycollective/<x> try-it --global-arg k=v
swamp behavior run try-it <method>
# write manifest.yaml, README.md, LICENSE
swamp extension version --manifest extensions/behaviors/manifest.yaml
# set manifest version AND the type's version to the value printed
swamp extension fmt extensions/behaviors/manifest.yaml
swamp extension fmt extensions/behaviors/manifest.yaml --check
swamp extension quality extensions/behaviors/manifest.yaml
swamp extension push extensions/behaviors/manifest.yaml --dry-run
swamp extension push extensions/behaviors/manifest.yaml --dry-run --json   # adversarial-review skeleton
swamp extension push extensions/behaviors/manifest.yaml
```

- Authoring is exploratory and ungated. Publishing is linear and gated, because a pushed version is immutable.
- `fmt`, `quality`, `push` accept a manifest file or the directory holding it, from any Swamp repo.
- The dry run builds the archive, runs every check, asks the registry its questions read-only, lists every API call, never prompts, never uploads. It exits non-zero on any failed check or an unreachable registry.
- The manual names two Claude Code skills for this: `swamp-extension` (performs the adversarial review and writes the report) and `/swamp-extension-publish` (walks the gates before allowing the push).

## Manifest

Source: https://swamp-club.com/manual/reference/extensions/manifest

Real example (https://swamp-club.com/manual/tutorials/publish-an-extension):

```yaml
manifestVersion: 1

name: "@my-collective/text-entropy"
version: "2026.05.31.1"
description: "Measure the Shannon entropy of a piece of text"
repository: "https://github.com/my-collective/text-entropy"
license: MIT

behaviors:
  - text_entropy.ts

additionalFiles:
  - README.md
  - LICENSE.md

labels:
  - text
  - analysis
```

| Field | Req | Rules |
|---|---|---|
| `manifestVersion` | Yes | `1` only |
| `name` | Yes | `@[a-z0-9_-]+/[a-z0-9_-]+(/[a-z0-9_-]+)*`. Collective must be yours. |
| `version` | Yes | CalVer `YYYY.MM.DD.MICRO`, real date. Unique per name across all channels. |
| content arrays | ≥1 | `behaviors`, `workflows`, `vaults`, `datastores`, `reports`, `webhooks`, `skills`, `apps` |
| `description` | No | Earns `description` point |
| `repository` | No | Valid URL. Push warns when absent. Earns `repository-verified` if public on an allowlisted host. |
| `license` | No | SPDX expression, ≤512 chars |
| `releaseNotes` | No | ≤5000 chars; `--release-notes` overrides |
| `visibility` | No | `public` or `private`; `--visibility` overrides. Fixed by first push. |
| `platforms` | No | `linux-x86_64`, `linux-aarch64`, `darwin-x86_64`, `darwin-aarch64`, `windows-x86_64`. Empty = all. Informational only. |
| `labels` | No | Search/filter tags |
| `dependencies` | No | Other extensions; each must contain `/`. Pulled with the extension. Max resolution depth 10. |
| `minSwampVersion` | No | `YYYYMMDD.HHMMSS.PATCH`, no `-sha`. Older Swamp refuses with `swamp_too_old`. |
| `shares` | No | Serve federation documents. Swamp 20261219.032850.0+. Does not satisfy the content requirement. |
| `paths` | No | `{ base: typedDir \| manifest }`; unknown keys rejected |
| `include` | No | Helper `.ts` copied under `models/`, not bundled or checked. For `Deno.Command` scripts. Files only. |
| `additionalFiles` | No | Non-code files to `files/`. Resolved from the manifest folder. Files only; allowed extensions only. |
| `binaries` | No | Executables to `files/`, ≤50 entries, any extension, exec bit kept. Shown under a Security Notice; pull warns. |

- List only entry points. Local imports resolve recursively and ship; each entry point is bundled with zod externalized.
- Every path is relative and downward-only. `..`, leading `/`, backslash traversal are rejected.
- `models:` and `behaviors:` both present: `models` is read and `behaviors` silently ignored. Set one.
- All content (behavior types, vault types, workflow names, datastore types, report names) must use the manifest's collective prefix.
- Pulled extensions keep `files/` under `.swamp/pulled-extensions/<name>/`.

Validation messages:

| Cause | Message |
|---|---|
| No `manifestVersion` | `Extension manifest is missing 'manifestVersion'. Add 'manifestVersion: 1' to your manifest.` |
| Unscoped name | `Extension name must be scoped: @collective/name (lowercase, alphanumeric, hyphens, underscores, additional /segments allowed)` |
| Bad version | `Version must be valid CalVer format: YYYY.MM.DD.MICRO` |
| No content | `Extension must include at least one model, workflow, vault, datastore, report, webhook, or skill` |
| Dependency without `/` | `Dependencies must include a slash (e.g., @collective/name)` |
| Directory listed | `Additional file is a directory: docs (at ...). additionalFiles lists files, not directories; list each file under docs/ individually.` |
| Entry not found | Lists the paths tried; fix with `--extensions-dir` or `paths.base: manifest` |

Archive layout (what the scorer sees):

```
extension/
  manifest.yaml            # entry points rewritten under models:
  quality.yaml
  dependency-audit.json
  models/                  # behavior sources and include files
  bundles/                 # one .js per behavior entry point
  workflows/  vaults/  vault-bundles/  datastores/  datastore-bundles/
  reports/  report-bundles/  webhooks/  webhook-bundles/  skills/  apps/
  files/                   # additionalFiles and binaries
```

## Dependencies and imports

Sources: https://swamp-club.com/manual/reference/extensions/dependencies, https://swamp-club.com/manual/how-to/extensions/create-and-publish#pin-your-imports

| You write | Ships as | Dependency-trust cost |
|---|---|---|
| `npm:zod@4` (any zod) | as written; Swamp provides it | none, never audited |
| `npm:lodash-es@4.17.21`, `jsr:@std/assert@1.0.0` | as written | audited |
| `npm:ms@^2` with committed `deno.lock` | the locked exact version | audited |
| range/dist-tag, no lock | the version resolved at push, exact | audited; 1 of 2 points lost |
| bare import via `deno.json` `imports` | the resolved target, exact | as its target |
| `package.json` npm deps in `node_modules` | `npm:<name>@<installed>` | audited per installed copy |
| URL import, git/`file:`/`link:`/`workspace:` dep | as written; bundle holds code | not audited; both points lost |
| `node:` builtin, relative import inside repo | as written | none |

Refused before bundling: `@v1.2.3` spelling, comparator/hyphen/`||` ranges, unpinned `npm:ms`, JSR dist-tags, a `deno.json`/`package.json`/workspace root above the repository, relative imports outside the repo, dynamic `import()`.

- `fmt`, `quality`, `push` read the lock read-only. An out-of-date lock is refused: `... deno.lock is out of date with .../deno.json, and push and quality never rewrite your lockfile. Run \`deno install --entrypoint ...\` ...`. Run that, commit the lock, retry.
- A lock is stronger than top-level pins: it also fixes transitive versions.
- No `deno.json`, `deno.lock`, `package.json`, `node_modules` or `.npmrc` ships. The versions ship inside the source and `dependency-audit.json`.
- A bare import the registry's scorer cannot resolve (`bare-specifiers`) zeroes the documentation factors. `quality` exits non-zero; `push` warns. Map it to an explicit `npm:`/`jsr:` specifier.

## Versions (CalVer)

Source: https://swamp-club.com/manual/reference/extensions/manifest#version

- Format `YYYY.MM.DD.MICRO`, a valid calendar date. Micro counts from 1 each day.
- Get the next free version from the registry; do not guess: `swamp extension version --manifest <manifest>` prints `Next version (today): "2026.10.14.1"`.
- Set it in `manifest.yaml` and in the behavior's `version`. If the type schema changed, add an `upgrades` entry ending at that version.
- `--version-suffix epoch` sets micro to a Unix timestamp (`2026.06.18.1750263600`).
- A version exists once across stable, rc and beta. Interactive push offers bump or promote when taken; `--yes` never promotes.

## Push checks

Source: https://swamp-club.com/manual/reference/extensions/manifest#push-checks

Hard errors (block push):

| Check | Limit |
|---|---|
| File count | 150 |
| One file | 1 MB |
| Total | 10 MB |
| File types | `.ts`, `.json`, `.md`, `.yaml`, `.yml`, `.txt`; plus `binaries` entries and bare `LICENSE`, `COPYING`, `COPYING-EXCEPTION`, `NOTICE`, `PATENTS`, `AUTHORS`, `CONTRIBUTORS` |
| Hidden files, symlinks | not allowed |
| `eval()`, `new Function()` | rejected |
| Dynamic `import()` | rejected |
| Formatting / lint | must pass `deno fmt --check` / `deno lint` under the project Deno config |
| Dependency trust | npm version deprecated while `latest` is too; HIGH/CRITICAL/unknown OSV advisory; missing JSR package or version |
| Upgrade chain | must be valid |

Warnings (prompt, acceptable): `Deno.Command()` use, lines >500 non-whitespace chars, 100+ char base64 runs in `.ts`, IPv4 literals in `.md`/`.txt` outside RFC 5737, loopback and link-local ranges.

Example errors:

```
Safety errors (push blocked):
  "extensions/behaviors/helper.sh": 'File extension ".sh" is not allowed. Allowed: .ts, .json, .md, .yaml, .yml, .txt'
Dependency trust errors (push blocked):
  "lodash": "vulnerability GHSA-jf85-cpcp-j695 (CRITICAL)"
```

An executable in `additionalFiles` gets: `If this is an executable or binary file, move it to the \`binaries\` field in manifest.yaml instead.`

## Review warnings and declared acceptances

Source: https://swamp-club.com/manual/reference/extensions/publishing#review-warnings

| Rule | Fires when | Accept with |
|---|---|---|
| `testing-completeness` | behavior file has no sibling `_test.ts` | comment anywhere in the file, or `generated` in `quality.yaml` |
| `credentials-sensitive-field` | secret-looking schema field lacks `.meta({ sensitive: true })` | line comment |
| `schema-strictness` | `z.object({}).passthrough()` with no properties | line comment |
| `behavior-spelling` | `behaviors:` key, `extensions/behaviors/`, or `export const behavior` | `quality.yaml` without `file` |
| `long-line`, `base64-run`, `deno-command` | safety warnings | line comment |
| `ipv4-address-literals` | IPv4 in docs | line comment, or `quality.yaml` with `file` |
| `bare-specifiers` | bare import ships as written | not acceptable |
| `uncatalogued-model` | export the registry catalog cannot read | not acceptable |
| `adversarial-review-report` | report missing, stale, incomplete or has an `"issue"` verdict | not acceptable |
| `stale-acceptance` | an acceptance matches nothing | not acceptable; remove it |

Errors cannot be accepted. Accepting an error-level or unknown rule is itself an `invalid-acceptance` error that blocks the push.

Comment form (`.ts`, `.js`, `.tsx`, `.jsx`, `.md`), with a reason:

```ts
// swamp-quality-ignore testing-completeness: a pure function exercised by the README example
```

```md
<!-- swamp-quality-ignore ipv4-address-literals: documentation addresses -->
```

`quality.yaml` beside the manifest (never listed in it; ships at archive root; ≤50 entries, ≤64 KiB):

```yaml
version: 1
accept:
  - rule: behavior-spelling
    reason: every client and worker runs a release that reads the behavior spelling
  - rule: ipv4-address-literals
    file: hosts.txt
    reason: documentation addresses from a private range
```

Adversarial-review report: run `push --dry-run --json`, take the `skeleton` under `warnings.review` for `adversarial-review-report`, write it to the `file` path it names, fill `reviewedAt` and each dimension's `verdict` (`pass` / `issue` / `not-applicable`) and `note`. The path is bound to a content hash, so any source change invalidates it. A version bump does not carry a review over. The report is meant to be written by a reviewer (person or agent), not generated.

## Push

Source: https://swamp-club.com/manual/reference/extensions/publishing#push

| Flag | Effect |
|---|---|
| `--dry-run` | All checks plus read-only registry checks; no upload |
| `-y`, `--yes` (`-f`, `--force`) | Answer prompts; waive remaining warnings, listed as `Accepted N warnings with --yes:` |
| `--channel beta\|rc\|stable` | Default `stable` |
| `--visibility public\|private` | Private needs a paid plan or active trial |
| `--release-notes <text>` | ≤5000 chars |
| `--version-suffix epoch` | Micro = Unix time |
| `--skip-upgrade-check` | Silence the bumped-without-upgrade warning |
| `--extensions-dir <dir>` | The directory that contains `extensions/` |

Registry checks, in order: `authentication`, `reserved collective`, `collective membership`, `private entitlement` (private only), `version exists`. Statuses `passed` / `failed` / `not-run`.

Common failures:

```
version exists: failed — Version 2026.09.28.1 already exists for @swamp/ssh.
collective membership: failed — Extension collective "@acme-not-mine" is not one of your collectives (@skunk-ape, @swamp). Use one of: @skunk-ape, @swamp
Error: Collective "@ended-trial"'s 30-day free trial has ended. Private extensions need a paid plan; upgrade at https://swamp-club.com/o/ended-trial/billing.
```

- Interactive push asks `Continue with push despite warnings? [y/N]`, then `Push <name>@<v> to registry (channel: stable)? [y/N]`. N prints `Push cancelled.` and exits 0.
- CI: set `SWAMP_API_KEY` to a collective token with `extensions:push`; pass `--yes`. The auth line reads `Signed in with an API token for @<collective> (fingerprint ...)`.
- Content hash depends only on the extension's files, version and layout under the extensions root. To match CI's hash, dry-run with the extension directory as the root (`swamp extension push ../ext --dry-run --json`, compare `contentHash`).
- Version drift check is advisory: `unable to check for version drift — no previously published version found in the registry (this is expected on first publish)`.
- Visibility: an omitted value gives public for a public collective, private for a private one. First push fixes it. `--visibility private` on an already-public extension returns `409`. Private extensions 404 for outsiders everywhere, including `pull`.

## Channels and promotion

Sources: https://swamp-club.com/manual/reference/extensions#release-channels, https://swamp-club.com/manual/how-to/extensions/publish-prerelease

| Channel | Use |
|---|---|
| `stable` | Default for every command; only channel auto-resolve and dependency resolution consider |
| `rc` | Release candidates |
| `beta` | Integration testing |

```bash
swamp extension push <manifest> --channel beta
swamp extension pull @mycollective/my-ext --channel beta                 # follow beta
swamp extension pull @mycollective/my-ext@2026.06.10.1 --channel beta    # exact version, follow beta
swamp extension promote @mycollective/my-ext 2026.06.10.1 --channel rc
swamp extension promote @mycollective/my-ext 2026.06.10.1 --channel stable
swamp extension promote extensions/behaviors/manifest.yaml --channel stable
swamp extension search my-ext --channel rc --channel beta
```

- Promotion is metadata only; the archive does not change. Allowed: beta→rc, beta→stable, rc→stable. Never down. Yanked versions cannot be promoted.
- The lockfile records `channel` (what `update`/`outdated` follow) and `publishedChannel`. Pulling a beta without `--channel` installs it but keeps following stable, and warns; `list` shows `[beta, following stable]`.

## Scorecard

Sources: https://swamp-club.com/manual/reference/extensions/scorecard-rubric, https://swamp-club.com/manual/how-to/extensions/improve-score

Rubric v6, divisor 16. Same scoring package (`@swamp-club/extension-scoring`) in the CLI and the registry.

| Factor | Pts | Earn it |
|---|---|---|
| `has-readme` | 2 | `README.md` (also `README.MD`, `readme.md`, `Readme.md`; not `ReadMe.md`) at root or listed in `additionalFiles` |
| `readme-example` | 1 | ≥1 fenced code block |
| `rich-readme` | 1 | ≥500 chars and ≥2 fenced code blocks |
| `symbols-docs` | 1 | JSDoc on ≥80% of exported symbols across entry points |
| `fast-check` | 1 | Deprecated; always earned |
| `description` | 1 | Non-blank manifest `description` |
| `platforms` | 2 | Any `platforms` list, including empty |
| `has-license` | 1 | Valid SPDX `license:` |
| `license-file` | 1 | Non-empty `LICENSE`/`LICENSE.md`/`LICENSE.txt`/`COPYING` listed in `additionalFiles` |
| `repository-verified` | 2 | Public repo on github.com, gitlab.com, codeberg.org or bitbucket.org, checked via the host API; or private extension with collective-attested private source hosting |
| `dependency-trust` | 2 | No blocker or unaudited dependency (0 pts if any); one loose specifier costs 1 |
| `secret-safe-docs` | 1 | No unaccepted `secret-unsafe-docs` finding |

Grades: A ≥90%, B ≥75%, C ≥60%, D ≥40%, F <40%. Percentage rounds down.

- Locally, `repository-verified` is `provisional` (0 pts, still in the divisor): a perfect extension shows `14/16 points (87%, grade B, +2 pending server verification: 100% (A) ...)`.
- `quality --isolated` runs `deno doc` like the registry (empty cache, no credentials).
- Per-version factors change only on a new version or the owner's "Rescore". `description`, `platforms` update instantly when edited on the registry. Repository verification caches 7 days (verified) / 1 hour (unverified); a URL change re-checks immediately.
- Dependency-trust warnings that cost nothing: MEDIUM advisory, license outside MIT/Apache-2.0/BSD-2/BSD-3/ISC/0BSD/MPL-2.0/Unlicense/CC0-1.0, no maintainers, <1,000 weekly downloads, latest publish >24 months old. Max 50 dependencies queried.
- `secret-unsafe-docs` fires on: `vault://`, `<vault:`, `{{ vault ... }}` without `$`, `swamp vault set`; a secret `--global-arg`/`--input` that is not `${{ ... }}`; a value passed to `swamp vault put` on the command line; full-length real credentials. Fix: `swamp vault put my-vault api-token` (prompts), `--global-arg 'token=${{ vault.get(my-vault, api-token) }}'`, placeholders like `glpat-xxxxxxxxxxxxxxxxxxxx`, `example.com` URLs.
- "My score did not move": the README or LICENSE is not in `additionalFiles`, so it is not in the tarball. List it, republish or Rescore.

## Licenses

Sources: https://swamp-club.com/manual/how-to/extensions/declare-a-license, https://swamp-club.com/manual/explanation/extension-licenses

- Two separate points: `license: MIT` in the manifest, and a license file in `additionalFiles`.
- SPDX ids only, exactly as the SPDX list spells them. `GPL-2.0` (deprecated) and `+` do not count; use `GPL-2.0-only` / `GPL-2.0-or-later`. `LicenseRef-` does not count. Operators `AND`, `OR`, `WITH` uppercase.
- An invalid expression does not block the push; the version publishes with no license and a warning.
- The registry's license setting is gone; `PATCH` with `license` is refused. The manifest is the only place. A license applies from the next version pushed.

## Deprecate, yank, visibility

Source: https://swamp-club.com/manual/reference/extensions/publishing#deprecate

```bash
swamp extension deprecate @mycollective/old-tool --reason "Use @mycollective/new-tool instead" --superseded-by @mycollective/new-tool
swamp extension undeprecate @mycollective/old-tool
swamp extension yank @myorg/ext 2026.06.10.1 --reason "critical bug" [--channel rc]
swamp extension yank @myorg/ext --reason "..."          # whole extension
swamp extension unyank @myorg/ext 2026.06.10.1
swamp extension visibility @myorg/ext [--set public|private] [--dry-run]
```

| Action | Effect | Use for |
|---|---|---|
| Deprecate | Still pullable; flagged in search, info, pull; optional successor | "A better option exists" |
| Yank | No download at all, including exact pins and lockfile restore. Local copies untouched. | Compromised code, leaked secrets, critical defects |

- Both are reversible; neither deletes the version.
- `--reason` is required for deprecate and yank.
- A collective token with `extensions:push` can make an extension public, not private. Private needs a signed-in owner and entitlement.

## Installing and trusting extensions

Sources: https://swamp-club.com/manual/reference/extensions/management, https://swamp-club.com/manual/how-to/set-up-extension-trust

```bash
swamp extension search [q] [--collective c] [--label l] [--content-type behaviors] [--platform p] [--sort new] [--per-page n]
swamp extension info @swamp/gcp/workstations [--verbose]
swamp extension pull @swamp/gcp/workstations[@2026.05.01.1] [--channel beta] [-y]
swamp extension install                  # restore lockfile versions after clone / in CI
swamp extension list [--check-updates]
swamp extension outdated                 # exit 1 when any update is available
swamp extension update [name] [--check]
swamp extension rm <name> [-y]
swamp extension trust list
swamp extension trust add myorg
swamp extension trust rm myorg
swamp extension trust auto-trust true|false
```

- Lockfile: `extensions/models/upstream_extensions.json`. Commit it.
- Pull extracts to `.swamp/pulled-extensions/<name>/` and bundles to `.swamp/bundles/<hash>/`. It keeps the publisher's bundles after checking each against `dependency-audit.json`, so consumers run what the registry audited.
- `--content-type behaviors` is sent as `models`.
- Trust is per repository. Trusted collectives install and auto-resolve without prompting. Untrusted ones still work with an explicit `pull`; running a behavior from an untrusted collective refuses with an error naming it.
- `auto-trust true` trusts every collective the signed-in identity belongs to. Default off. Leave it off in CI repos; keep an explicit list.
- On S3/GCS datastores with `managedConfig: true`, auto-resolved extensions live in that checkout only; `list` prints the `pull ... --force` command to share one.
- `list --check-updates` and `outdated` cache registry answers 24 h. A failed lookup reads as up to date for that window.
- Dependency trust (what you ship) and collective trust (who you pull from) share a word and nothing else.

## Reports

Sources: https://swamp-club.com/manual/reference/extensions/report, https://swamp-club.com/manual/how-to/extensions/create-report

```ts
// extensions/reports/tag_compliance.ts
export const report = {
  name: "@mycollective/tag-compliance",
  description: "Check resources for required tags",
  scope: "method" as const,
  labels: ["compliance", "governance"],
  async execute(context) {
    const violations = [];
    for (const handle of context.dataHandles) {
      const content = await context.dataRepository.getContent(
        context.modelType, context.modelId, handle.name, handle.version,
      );
      if (!content) continue;
      const data = JSON.parse(new TextDecoder().decode(content));
      const missing = ["env", "owner"].filter((t) => !(t in (data.tags ?? {})));
      if (missing.length > 0) violations.push({ resource: handle.name, missingTags: missing });
    }
    return {
      markdown: violations.length ? `## Tag Compliance\n\n${violations.length} missing tags` : "## Tag Compliance\n\nAll good.",
      json: { compliant: violations.length === 0, violations },
    };
  },
};
```

| `scope` | Runs | Context adds |
|---|---|---|
| `method` | after each method run | `modelType`, `modelId`, `methodName`, `dataHandles`, `dataRepository.getContent` |
| `workflow` | after each workflow run | plus `workflowId`, `workflowRunId`, `workflowName`, `workflowStatus`, `inputs`, `stepExecutions[]` (`stepName`, `modelName`, `methodName`, `status`) |
| `model` (behavior scope) | on demand, `swamp report run` | `swamp report search --scope behavior` accepts the synonym |

- Return `{ markdown, json }`.
- Wire: definition `reports: { require: ["@mycollective/tag-compliance"] }`, or `{ name, methods: [...] }`. Workflow YAML takes a `reports:` block too. Precedence: workflow > definition > type default.
- Read back: `swamp report get <name> --behavior <def> [--json]`, `--workflow <wf>`; `swamp report describe <name>`.
- Inspect the data shape first: `swamp data query 'behaviorName == "<b>" && name == "<n>" && isLatest' --single --json`.

## Apps

Sources: https://swamp-club.com/manual/reference/extensions/app, https://swamp-club.com/manual/how-to/extensions/publish-an-app

A Swamp app is a sandboxed web page served by `swamp serve` and the dashboard.

```yaml
# extensions/apps/board/app.yaml
name: "@acme/board"
title: Board
entry: dist/index.html
bridge: 1
platform: "1.4"
capabilities: [data:read]
run: ["@acme/nightly"]
methods:
  - behavior: team-board
    type: "@acme/board"
    methods: [move_ticket, add_ticket]
```

- Grant only what the app calls. Capabilities: `runs:read`, `data:read`, `catalog:read`, `health:read`, `workers:read` (platform 1), `federation:read` (1.6), `microphone` (1.7), `files:read` (1.8, needs `files` patterns), `clipboard:write` (1.9).
- `platform` must be at least the platform of every capability named, or push and the registry refuse it.
- Build: `cd extensions/apps/board && bun install && swamp app build`. Commit `bun.lock`; push refuses a lock that does not satisfy `package.json`. Shipped `dependencies` are audited; `devDependencies` are not.
- Manifest: `apps: [board]`. Ships `app.yaml`, the `entry` folder, `package.json`, `bun.lock`; never sources or `node_modules`.
- Limits: 5,000,000 bytes per file, 500 files and 25,000,000 bytes per app, 50 MiB compressed archive.
- Consumer: `swamp extension pull @acme/board` then `swamp app approve @acme/board` (needs `admin` on `access:swamp/app-approval`). Re-approve when a version asks for more. Under serve, grant viewers `read` on `access:swamp/apps/@acme/board`.
- If the app calls an external site, name it and what it sends in the README.
- Swamp releases without app support install the extension without its apps and fail on an apps-only extension; the versions API sets `swampRequirement`.

## Vault providers

Source: https://swamp-club.com/manual/reference/extensions/vault-provider

```ts
import { z } from "npm:zod@4";

export const vault = {
  type: "@mycollective/kv-vault",
  name: "KV Vault",
  description: "Store secrets in a key-value API",
  configSchema: z.object({
    endpoint: z.string().url().describe("Backend API endpoint"),
    token: z.string().describe("Authentication token"),
  }),
  createProvider(name: string, config: Record<string, unknown>) {
    // parse config, return { get, put, list, getName }
  },
};
```

| Method | Contract |
|---|---|
| `get(secretKey)` | Return the value; throw if missing |
| `put(secretKey, secretValue)` | Create or overwrite |
| `list()` | Key names only, never values |
| `getName()` | The vault's user-assigned name |

- Optional annotations (duck-typed): `getAnnotation`, `putAnnotation`, `deleteAnnotation`, `listAnnotations`; `VaultAnnotation` = `{ url?, notes?, labels, updatedAt }`.
- A collective token creating a custom-provider vault needs the `vault:*` scope.
- Manifest: `vaults: [kv_vault.ts]`. Config fields named like secrets count for `secret-safe-docs`; mark them `.meta({ sensitive: true })`.

## Datastore providers

Source: https://swamp-club.com/manual/reference/extensions/datastore-provider. The interface is large; read the live page before writing one.

```ts
export const datastore = {
  type: "@mycollective/my-datastore",
  name: "My Datastore",
  description: "Store data in my backend",
  configSchema: z.object({ bucket: z.string(), region: z.string().optional() }),
  createProvider(config: Record<string, unknown>): DatastoreProvider { /* ... */ },
};
```

- Required provider methods: `createLock(datastorePath, options?)`, `createVerifier()`, `resolveDatastorePath(repoDir)`.
- Optional: `createSyncService`, `resolveCachePath`, `datastoreControlPlaneStore`, `registerNamespace`, `listNamespaces`, `holdsV2Data`, `datastoreWideLease`, `storage`, `replicaTarget` + `replicaPaths` (both or neither), `migrationLocator`, `migrationTargetConfig`.
- Hosting v3 needs `datastoreWideLease: true`, `datastoreControlPlaneStore`, `storage`, `listNamespaces`, and a sync service with `fetchContent` and `controlPlaneStore`. See https://swamp-club.com/manual/how-to/extensions/host-a-v3-datastore.
- `datastoreControlPlaneStore()` runs before every command; keep construction request-free.
- Conformance tests: `assertSyncServiceConformance`, `assertSyncServiceRoundTripConformance`, `assertDatastoreControlPlaneStoreConformance`, `assertV3HostingConformance` from `@swamp-club/swamp-testing`. Import it from test files only, or the packager bundles it.
- A collective token needs the `datastore:*` scope. Manifest: `datastores: [my_datastore.ts]`.

## Webhooks and skills

Source: https://swamp-club.com/manual/reference/extensions/manifest#webhooks

```ts
export const webhook = {
  type: "@collective/name",
  name: "Human-readable name",
  description: "What this webhook handler does",
  configSchema: {},
  createHandler(config) {
    return {
      signatureHeader: "X-Custom-Header",
      requiredHeaders: ["X-Custom-Header"],
      verify(body, headers, secret) { /* return true if signature valid */ },
      transform(body, redactedHeaders) { /* optional */ },
      respond(payload) { /* optional: { status, headers?, body?, enqueue } */ },
    };
  },
};
```

Skills (`skills: [swamp-deploy]`): directories with a `SKILL.md` carrying `name` and `description` frontmatter. Looked up beside the manifest (with `paths.base: manifest`), then the extensions root's skill dir, then the project's (`.claude/skills/`, `.cursor/skills/`, `.agents/skills/`, `.kiro/skills/`). Never `~/.claude/skills/`. Limits: 500 KB per file, 2 MB total. Swamp never executes them. A skills-only extension is valid; list the behavior extension it targets in `dependencies`.

## Registry API

Sources: https://swamp-club.com/manual/reference/extensions/publishing#registry-publication-api, https://swamp-club.com/manual/reference/collective-api, https://swamp-club.com/manual/reference/extensions/scorecard-rubric#score-api-fields

Read endpoints. The manual documents all but `search`; `search` and `/latest` are the public endpoints this skill's registry catalog snapshot was pulled from:

| Endpoint | Returns |
|---|---|
| `GET /api/v1/extensions/search?q=<q>&perPage=100&page=N` | Paged search; `licensed=true` filters to versions shipping a license file |
| `GET /api/v1/extensions/<urlencoded name>/latest` | Latest version, `latestVersionDetail` with grafts (`extensions`) and `acceptances` |
| `GET /api/v1/extensions/<name>/versions` | Versions: channel, dates, yank state, release notes, license, `swampRequirement` |
| `GET /api/v1/extensions/<name>@<version>` | Version detail with content listing and acceptances |
| `GET /api/v1/extensions/:name/score` | Scorecard: factors, `dependencyTrust` (`audited`, `blockers`, `warnings`, `notAudited`, `earnedPoints`), `secretDocs`, `docAnalysisError` |
| `GET /api/v1/openapi.json` | OpenAPI 3.1 for the collective API |

Publish (what `swamp extension push` does):

1. `POST /api/v1/extensions/push` `{ name, version, visibility?, archiveSize? }` → `uploadUrl`, `s3Key`, `extensionId`.
2. `PUT` the gzip archive to `uploadUrl`.
3. `POST /api/v1/extensions/confirm` `{ name, version, visibility?, license? }` → `201` with applied `visibility`.

Status codes: `400` bad JSON or visibility; `401` no auth; `403` namespace, scope or entitlement; `409` version exists, reservation or public→private conflict; `413` archive >50 MiB; `422` invalid metadata or archive rule broken (case-colliding paths, backslashes, Windows short names, >100,000 names).

Collective API (`/api/v1/collectives/{slug}`, `/members`, `/extensions`, ...) needs a personal key (`swamp_…`) or a collective token (`swamp_org_…`) with `collective:read`/`collective:write`. Membership writes accept a session only.

## Common mistakes

| Mistake | Fix |
|---|---|
| Writing a new type before searching the registry | `swamp extension search <term>` first |
| Manifest `name` or a content `type` in a collective you do not belong to | Use a collective `swamp auth whoami` lists; all content must share the manifest's prefix |
| Guessing the version | `swamp extension version --manifest <m>`; update manifest and type `version` |
| Bumping type `version` without an `upgrades` entry | Add `{ toVersion, upgradeAttributes: (old) => old }` |
| README or LICENSE on disk but not in `additionalFiles` | List each file; directories are refused |
| `ReadMe.md` | Use `README.md`, `README.MD`, `readme.md` or `Readme.md` |
| `license: GPL-2.0` or `LicenseRef-...` | Current SPDX id, e.g. `GPL-2.0-only` |
| Shell scripts in `additionalFiles` | Move to `binaries` |
| Helper scripts imported dynamically | Static imports only; `include` for `Deno.Command` helpers |
| Unpinned or ranged deps with no lock | Pin exact or commit `deno.lock` (and keep it current) |
| URL imports from deno.land | Use `jsr:`/`npm:`; URL imports cost both dependency-trust points |
| Bare imports the scorer cannot resolve | Map them to explicit `npm:`/`jsr:` specifiers |
| Both `models:` and `behaviors:` in a manifest | Keep one; `behaviors` is silently ignored when both exist |
| Behavior spelling while consumers run old Swamp | Use the model spelling, or accept `behavior-spelling` only once all clients are current |
| Accepting a warning without a reason, or accepting an error | Add a reason; errors cannot be accepted |
| Leaving stale acceptances | Remove them when `stale-acceptance` fires |
| Skipping the adversarial review | Fill the `--dry-run --json` skeleton at the path given; redo after each code change |
| Secrets in README examples | `${{ vault.get(...) }}`, `swamp vault put` prompts, placeholder tokens |
| Using `--yes` to make warnings go away | Fix or accept each with a reason; `--yes` only waives them for that push |
| Expecting the score to block or allow publish | The score never gates; dependency-trust blockers and safety errors do |
| Pushing public, then trying to hide it with `--visibility private` | Visibility is fixed at first push; the push returns 409. Decide before the first push; public→private needs a signed-in owner |
| Pulling a beta without `--channel` | Pass `--channel beta` so `update` follows beta |
| Expecting `update` to pick up rc/beta | Auto-resolve and dependency resolution read stable only |
| Yanking to mean "superseded" | Deprecate with `--superseded-by`; yank is for unsafe versions |
| `auto-trust true` in a CI repo | Explicit `swamp extension trust add` list |
| Not committing `extensions/models/upstream_extensions.json` | Commit it; run `swamp extension install` in CI |
| Importing `@swamp-club/swamp-testing` from non-test files | Test files only |
| Expecting `quality` to award `repository-verified` | Only the registry verifies; 14/16 locally is the ceiling |
