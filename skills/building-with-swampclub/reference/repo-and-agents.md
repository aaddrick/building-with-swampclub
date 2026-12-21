# Repository, datastore and agent setup

Install Swamp, initialize a repo, pick a datastore, wire up AI agents, and keep the install healthy. Ends with the account, telemetry and swamp-club commands an agent will meet.

Snapshot 2026-12-20. The live manual wins on conflict: https://swamp-club.com/manual/reference/repository-configuration

## Contents

- [Install and sign in](#install-and-sign-in)
- [Account requirement](#account-requirement)
- [`swamp start` vs `swamp repo init`](#swamp-start-vs-swamp-repo-init)
- [`swamp repo init` and `upgrade`](#swamp-repo-init-and-upgrade)
- [`.swamp.yaml`](#swampyaml)
- [Configuration layers](#configuration-layers)
- [Datastores](#datastores)
- [v3 datastores and v2 -> v3 migration](#v3-datastores-and-v2---v3-migration)
- [Solo to team: collaborate](#solo-to-team-collaborate)
- [Agent integration model](#agent-integration-model)
- [Per-agent setup](#per-agent-setup)
- [Custom agent tools](#custom-agent-tools)
- [Plugins (Claude Code, Codex)](#plugins-claude-code-codex)
- [Doctor and troubleshooting](#doctor-and-troubleshooting)
- [Run tracker, locks and audit](#run-tracker-locks-and-audit)
- [OpenTelemetry](#opentelemetry)
- [Usage telemetry and opting out](#usage-telemetry-and-opting-out)
- [Updates and background autoupdating](#updates-and-background-autoupdating)
- [Shell completions](#shell-completions)
- [swamp-club commands: issue, inbox, invite, subscription](#swamp-club-commands-issue-inbox-invite-subscription)
- [Common mistakes](#common-mistakes)

## Install and sign in

```bash
curl -fsSL https://swamp-club.com/install.sh | sh          # macOS / Linux, into ~/.local/bin
irm https://swamp-club.com/install.ps1 | iex               # Windows PowerShell
swamp version
swamp auth login                                           # browser sign-in to swamp-club.com
swamp auth whoami
```

- "command not found": `exec $SHELL`, then add `~/.local/bin` to `PATH`.
- Windows installs to `C:\Program Files\swamp` (admin) or `%LOCALAPPDATA%\swamp`. Pin with `-Version`, relocate with `-Destination`.
- `SWAMP_HOME` moves the whole home (`~/.swamp`: binary, Deno runtime, caches, login). Use it when AppLocker/WDAC only allows certain folders. Agent skills stay in each agent's own skills folder.
- CI and containers: a collective token as `SWAMP_API_KEY` plus `SWAMP_SIGNIN_TOKEN` (see `reference/serve-and-remote.md`).

```yaml
# GitHub Actions
env:
  SWAMP_API_KEY: ${{ secrets.SWAMP_API_KEY }}
  SWAMP_SIGNIN_TOKEN: ${{ secrets.SWAMP_SIGNIN_TOKEN }}
steps:
  - uses: actions/checkout@v4
  - run: curl -fsSL https://swamp-club.com/install.sh | sh
  - run: swamp workflow run deploy
```

Sources: https://swamp-club.com/manual/how-to/install-swamp, https://swamp-club.com/manual/how-to/authenticate-with-api-keys

## Account requirement

Every Swamp command needs a swamp-club.com account, including fully local repos with a filesystem datastore and a `local_encryption` vault.

| Exempt (no credential) | Needs a credential |
|---|---|
| bare `swamp`, `--help`, `--version`, `help`, `version`, `completions`, `update`, `auth`, `auth login/logout/whoami`, `start`, `start status` | Everything else, including `repo init`, `serve`, `worker` (except `worker connect`, which can pass via the serve that enrolls it) |

- Credentials: `swamp auth login`, `SWAMP_API_KEY`, `SWAMP_API_KEY_FILE` (not both), `--club-api-key-file` on serve.
- swamp-club returns a signed proof (Ed25519 + ML-DSA-65), valid 14 days for a login, refreshed after 7 days. While it is valid, Swamp runs with swamp-club.com unreachable.
- With no valid proof and swamp-club unreachable, the command is blocked. Collective tokens with a signin token avoid that in CI.
- Team features need scopes on a collective token: `datastore:*`, `vault:*`, `serve:*`, `oauth:manage`.
- 2FA on swamp-club applies only to password sign-in; `swamp auth login` and API keys are unchanged. https://swamp-club.com/manual/how-to/set-up-two-factor-authentication

Source: https://swamp-club.com/manual/reference/swamp-account-requirement

## `swamp start` vs `swamp repo init`

| | `swamp start` | `swamp repo init` |
|---|---|---|
| For | A person at a desktop with a browser | CI, containers, a repo you set up yourself, an agent working in an existing folder |
| Does | Opens a page on `127.0.0.1`, signs in, creates/imports/picks a workspace, saves the task as `tasks/<date>-<slug>.md`, launches an agent in a new terminal | Writes `.swamp.yaml`, directories, the `default` vault, agent scaffolding |
| Credential | Not needed to start; page shows only sign-in until signed in | Needed |

```bash
swamp start [--no-browser] [--host 0.0.0.0] [--port N] [--trusted-hosts h]
swamp start --workspace my-workspace [--path ~/code]
swamp start status
```

- Every run prints a new link; old links stop working. It stops after 10 minutes with no page open. Do not run it under launchd/systemd; use `swamp serve host` for always-on workspaces.
- `--host 0.0.0.0` serves over plain HTTP; anyone with the link can launch agents on the machine.
- Launch Agent resumes the last conversation for Claude Code, Codex and OpenCode.

Source: https://swamp-club.com/manual/how-to/start-a-task-with-swamp-start

## `swamp repo init` and `upgrade`

```bash
swamp repo init                                  # default tool: claude
swamp repo init --tool codex --tool claude       # multiple tools; first is primary
swamp repo init --tool none                      # CLI only (cannot combine with other tools)
swamp repo init --no-vault                       # no default vault, no defaultVault
swamp repo init --force                          # reinitialize; keeps an existing default vault
swamp repo upgrade                               # refresh skills, instructions, hooks; keep tool list
swamp repo upgrade --tool claude --tool kiro     # REPLACES the tool list
swamp repo upgrade --include-gitignore
```

Created layout:

```
my-repo/
  .swamp.yaml
  .gitignore
  models/                 # behavior definitions (legacy directory name)
  workflows/
  vaults/
    local_encryption/<id>.yaml    # the default vault
  .swamp/                 # runtime: audit, data, definitions-evaluated, outputs,
                          # secrets, vault-bundles, workflow-runs, workflows-evaluated
```

- `.swamp/` is gitignored by the managed `.gitignore`. Runtime data and secrets never enter git.
- `upgrade` never adds the default vault to an existing repo.
- Removing a tool from the list leaves its files on disk.
- Repo resolution: `--repo-dir` > `SWAMP_REPO_DIR` > walk up from cwd to the git root (or 10 levels outside git). `repo init` always writes at the given path, even inside another repo.

Source: https://swamp-club.com/manual/reference/repository-configuration#initialization

## `.swamp.yaml`

```yaml
swampVersion: 20260430.202457.0
initializedAt: "2026-04-30T20:45:49.030Z"
upgradedAt: "2026-04-30T20:45:49.312Z"
repoId: 94735c06-fc0a-4d77-b712-04fbd801b18d
tools:
  - claude
  - kiro
gitignoreManaged: true
defaultVault: default
logLevel: debug
telemetryDisabled: false
modelsDir: custom/behaviors
workflowsDir: custom/workflows
vaultsDir: custom/vaults
trustedCollectives: # default is ["swamp"]
  - swamp
  - my-collective
trustMemberCollectives: true # default false
garbageCollection:
  outputs: 14d
  workflowRuns: 7d
resourceSize:
  warnBytes: 33554432
  maxBytes: 268435456
datastore:
  type: filesystem
  path: /data/swamp-store
```

| Field | Decision |
|---|---|
| `tools` | Agents to scaffold; first is primary (audit attribution, extension skills dir, doctor checks) |
| `defaultVault` | Always set when the repo has more than one vault (see `reference/vaults.md`) |
| `trustedCollectives` / `trustMemberCollectives` | Which collectives' extensions auto-install. `[]` and `false` stop automatic registry installs |
| `garbageCollection`, `autoGc` | Retention for data, audit, bookkeeping, auto-definitions |
| `serverAddress` | Set in team mode; the checkout writes through serve |
| `telemetryDisabled`, `telemetryEndpoint` | Repo-wide opt-out; custom collector (gets your API key, use `https://`) |
| `datastore` | Backend; see below |

Unknown or misplaced keys are reported; check the reference before adding fields by hand.

Source: https://swamp-club.com/manual/reference/repository-configuration

## Configuration layers

Precedence, highest first: CLI flag > `SWAMP_*` env var > config file > default.

| Layer | Where | Holds |
|---|---|---|
| Repo | `.swamp.yaml` (git) | Team-shared: trust, GC, datastore, default vault |
| User | `swamp config set` (`~/.config/swamp/`) | Personal: `update.auto`, `update.cadence`, `update.restart-daemons`, `telemetry.collection`, `workspaces.dir` |
| Env | `SWAMP_REPO_DIR`, `SWAMP_LOG_LEVEL`, `SWAMP_NO_TELEMETRY`, `SWAMP_DATASTORE`, ... | CI and scripts |
| Flags | `--log-level debug`, `--repo-dir`, `--json`, `--no-telemetry` | One-off |
| Serve | `.swamp/serve.yaml` | Server operations (port, auth, TLS, webhooks); same slot as `.swamp.yaml` |

Exceptions:

- Telemetry opt-outs combine: any layer that says off wins, none can turn it back on.
- Datastore resolution puts `SWAMP_DATASTORE` above the CLI `--datastore` argument.
- `swamp config get|set|list` manages user settings.

Sources: https://swamp-club.com/manual/explanation/configuration-layers, https://swamp-club.com/manual/reference/datastore-configuration#resolution-priority

## Datastores

The datastore holds runtime artifacts (data, runs, evaluated definitions). Definitions stay in git (`models/`, `workflows/`, `vaults/`) unless managed config moves them into the datastore. Audit logs, the telemetry spool and run logs always stay in the checkout's own `.swamp/`. `local_encryption` secrets are never synced.

| Backend | Use when | Setup |
|---|---|---|
| `filesystem` at `.swamp/` (default) | One person, one machine | nothing |
| `filesystem` at a shared path (NFS) | Several machines, no cloud | `swamp datastore setup filesystem --path /data/swamp-store` |
| `@swamp/s3-datastore` | Team on AWS or S3-compatible (MinIO, Spaces, R2) | `swamp datastore setup extension @swamp/s3-datastore --config '{"bucket":"my-bucket","prefix":"swamp","region":"us-east-1"}'` |
| `@swamp/gcs-datastore` | Team on GCP | `swamp datastore setup extension @swamp/gcs-datastore --config '{"bucket":"my-bucket","prefix":"swamp","projectId":"my-project"}'` |
| Custom `@collective/name` | Another backend | Implement the [Datastore Provider](https://swamp-club.com/manual/reference/extensions/datastore-provider) |

```yaml
datastore:
  type: "@swamp/s3-datastore"
  config:
    bucket: my-swamp-bucket
    prefix: project-name
    region: us-east-1
```

- Extension backends need `datastore:*` on a collective token. Legacy `type: s3` is remapped. `swamp datastore setup s3` is removed; use `setup extension`.
- Setup migrates `.swamp/` to the new backend under a 300 s sync timeout. Raise it with `--timeout <s>` (up to 21600) for large first pushes; a silent stall is this timeout, not credentials.
- S3 IAM for teammates: `s3:HeadBucket`, `GetObject`, `PutObject`, `DeleteObject`, `ListBucket`, `HeadObject`.
- Credentials come from the cloud SDK chain, never from `--config`. AWS SSO details are in `reference/vaults.md`.
- Lazy hydration is the default for remote backends: content downloads on first read, so `attributes` filters may see null for un-hydrated data.
- A SQLite catalog indexes the datastore per machine. It is a cache and rebuilds itself.
- Per-behavior locks (about 30 s TTL with heartbeat). Lock timeout exits `75`; retry with backoff. Stuck lock: `swamp datastore lock status`, `swamp datastore lock release --force`.
- `durable: true` (or `SWAMP_DATASTORE_DURABLE`) fsyncs each data version on filesystem datastores.
- Datastore config values accept `${{ env.X }}` and `${{ vault.get(...) }}`.

```bash
swamp datastore status
swamp datastore sync [--pull|--push]
swamp datastore log [--since <cursor>]
swamp datastore config migrate          # managedConfig: true; definitions move into the datastore
```

Sources: https://swamp-club.com/manual/reference/datastore-configuration, https://swamp-club.com/manual/explanation/datastore-architecture

## v3 datastores and v2 -> v3 migration

v3 keeps a commit log (filesystem directly; S3/GCS via Litestream). Format 2 is still the default; ask with `--format 3`. Team mode requires v3.

```bash
swamp datastore setup filesystem --path ~/swamp-v3 --format 3            # one writer at a time
swamp extension pull @swamp/s3-datastore
swamp datastore setup extension @swamp/s3-datastore --format 3 \
  --config '{"bucket":"my-bucket","prefix":"swamp","region":"us-east-1"}'
```

- Requires an empty repo and an empty location; `@swamp/s3-datastore` or `@swamp/gcs-datastore` 2026.10.16.5 or later; macOS or Linux (arm64/x86_64) for bucket v3. Not through `--server`.
- Litestream reads its own cloud credentials (AWS default chain, Google ADC).

Migrate an existing v2 datastore with history:

```bash
swamp datastore migrate-v3 rehearse --target ../datastore-v3     # repeatable; v2 keeps working
swamp datastore migrate-v3 cutover --target ../datastore-v3      # freezes writes (~4 min per million files)
swamp datastore migrate-v3 cutover --to prefix=swamp-v3          # bucket variant
swamp datastore migrate-v3 finish                                # bucket/extension datastores
swamp datastore migrate-v3 revert
```

- Run it on the machine that holds the repository. For a served datastore, stop serve first; `migrate-v3 --server` is refused.
- Stop other Swamp writers. Keep v2 until v3 is checked. Have room for a full copy. Bucket cutover needs macOS/Linux.
- If a rehearsal is refused for v2 index damage: `swamp doctor datastores --repair`.

Sources: https://swamp-club.com/manual/how-to/create-a-v3-datastore, https://swamp-club.com/manual/how-to/migrate-a-v2-datastore-to-v3

## Solo to team: collaborate

Order of operations to share a working repo:

1. `swamp datastore setup extension @swamp/s3-datastore --config '{"bucket":"my-team-bucket","prefix":"swamp-data","region":"us-east-1"}'`, then `swamp datastore status`.
2. Vaults: either keep `local_encryption` (each teammate runs `swamp vault put` for personal credentials) or `swamp vault migrate my-secrets --to-type @swamp/aws-sm --config '{"region":"us-east-1"}' --dry-run`, then without `--dry-run`. Check with `swamp doctor vaults`.
3. Commit `.swamp.yaml`, `vaults/`, `extensions/` (the lockfile pins `@swamp/s3-datastore` and `@swamp/aws-sm`).
4. A teammate clones and runs any command. `@swamp` extensions auto-install from the lockfile; the datastore hydrates; vault secrets resolve with their own cloud credentials.
5. For scheduling, gates and access control, add `swamp serve` (see `reference/serve-and-remote.md`). Configure a remote serve's datastore and vaults with `--server` (no SSH).

Ask the agent to "help me share this repo": the bundled share skill walks the same steps.

Source: https://swamp-club.com/manual/how-to/collaborate

## Agent integration model

Three layers:

| Layer | What | Managed how |
|---|---|---|
| Instruction file | Rules (search for existing types first, wire data with CEL, verify before destructive ops) plus the skill list | Managed section; `instructionsMode: shared` (default, your text outside the section survives upgrades) or `owned` (Swamp overwrites the file) |
| Skills | Markdown + frontmatter, progressive disclosure (description -> body -> `references/`). Bundled: `swamp`, `swamp-getting-started` | Installed into each tool's skills dir; refreshed by `swamp update` (global dirs) and `swamp repo upgrade` |
| CLI | Human-readable output by default, `--json` for structure, self-describing schemas via `swamp behavior type search` / `describe` | |

- Claude Code loads skills natively. Other tools get the skill list in the instruction file and read skill bodies from disk.
- Built-in tools also get tool-specific extras: audit hooks recording shell commands to `.swamp/audit/commands-YYYY-MM-DD.jsonl`, permissions, doctor checks, harness detection. Custom tools get skills and instructions only.
- Multi-tool repos: each tool's scaffolding coexists. The first entry in `tools` is primary.
- On a team serve, agents use MCP and each workflow's `guidance` instead of the local skill files.

Source: https://swamp-club.com/manual/explanation/ai-agent-integration

## Per-agent setup

| Tool (`--tool`) | Instruction file | Bundled skills | Extras |
|---|---|---|---|
| `claude` (default) | `CLAUDE.md`, or `.claude/rules/swamp.md` when the repo has its own `AGENTS.md`, a symlinked `CLAUDE.md`, or an existing rules file | `~/.claude/skills/` | `.claude/settings.local.json`: allow-list for `Bash(swamp ...)` and audit hook (`swamp audit record --from-hook`, matcher `Bash|PowerShell`) |
| `codex` | `AGENTS.md` | `~/.agents/skills/` | none |
| `cursor` | `.cursor/rules/swamp.mdc` | `~/.agents/skills/` | Audit hooks |
| `copilot` | `AGENTS.md` | `~/.agents/skills/` | `.github/hooks/swamp-audit.json` (`postToolUse`, `postToolUseFailure`) |
| `kiro` | `.kiro/steering/swamp-rules.md` | `~/.kiro/skills/` | `.kiro/hooks/swamp-audit.json`, `.kiro/agents/swamp.json` (pre-approves `swamp`, blocks `swamp vault read-secret`), `.kiro/settings/cli.json` (default agent). Agent applies to kiro-cli only. |
| `opencode` | `AGENTS.md` | `~/.agents/skills/` | `.opencode/plugins/swamp-audit.ts` |
| `pi` | `AGENTS.md` | `~/.agents/skills/` | `.pi/extensions/swamp-audit.ts` |
| `amp` | `AGENTS.md` | `~/.agents/skills/` | `.amp/plugins/swamp.ts`: asks before any shell command containing `read-secret`, refuses when nobody can answer (`amp --execute`) |
| `antigravity` | `AGENTS.md` | `~/.agents/skills/` | `.agents/hooks.json` audit hook on `run_command` |

Notes:

- Claude Code reads `.claude/settings.local.json` from the git root. A repo nested below its git root, or a session started above it, does not run the hook; add the hook to user settings instead.
- Swamp never writes through a symlinked `CLAUDE.md`. If `CLAUDE.md` holds only Swamp's section and `AGENTS.md` has content, Swamp adds `@AGENTS.md` inside the section.
- If `.gitignore` covers `.claude/`, teammates get the rules file by running `swamp repo upgrade`.
- Kiro IDE reads permissions only outside the repo: choose Always allow, or edit `~/.kiro/settings/permissions.yaml`.
- The `.agents/` convention (Amp, Codex, Copilot, OpenCode, Antigravity): `AGENTS.md`, `~/.agents/skills/` for bundled skills, `.agents/skills/` for extension skills.
- To add a tool to an existing repo, pass the full list: `swamp repo upgrade --tool claude --tool kiro`.

Sources: https://swamp-club.com/manual/how-to/ai-agents, https://swamp-club.com/manual/how-to/ai-agents/claude-code, https://swamp-club.com/manual/how-to/ai-agents/kiro, https://swamp-club.com/manual/how-to/ai-agents/amp

## Custom agent tools

```bash
swamp agent setup              # wizard: instructions file, frontmatter, skills dir, mode
swamp agent list
swamp agent rm deepagents
swamp repo init --tool deepagents
```

```yaml
# .swamp-custom-tools.yaml
deepagents:
  instructionsFile: AGENTS.md
  instructionsMode: owned     # or shared (default)
  skillsDir: .deepagents/skills
```

- `skillsDir` starting with `~/` is global: installed once, refreshed by `swamp update` (tracked in `~/.config/swamp/custom-tool-skill-dirs.json`).
- A repo-relative `skillsDir` is per-repo and only refreshed by `swamp repo upgrade`. Choose it to check skills into git.
- `shared` mode uses `# BEGIN swamp managed section` / `# END swamp managed section`.

Source: https://swamp-club.com/manual/how-to/ai-agents/custom-tools

## Plugins (Claude Code, Codex)

```bash
claude plugin marketplace add https://git.swamp-club.com/swamp-club/swamp-plugin.git
claude plugin install swamp@swamp-club
codex plugin marketplace add https://git.swamp-club.com/swamp-club/swamp-codex-plugin.git
codex plugin add swamp@swamp-club
swamp update                   # updates the binary and the plugin skills
```

Plugins give global skills only. Per-repo managed instructions, permissions and audit hooks still come from `swamp repo init`.

Sources: https://swamp-club.com/manual/how-to/ai-agents/claude-code-plugin, https://swamp-club.com/manual/how-to/ai-agents/codex-plugin

## Doctor and troubleshooting

Run all seven when something is off:

```bash
swamp doctor install       # binary path, ownership, writability, autoupdate
swamp doctor audit         # AI-tool audit integration (local only)
swamp doctor datastores [--repair [-y]]   # health, v3 readability, namespace contamination
swamp doctor extensions [--repair [--dry-run]]
swamp doctor workflows     # workflow YAML loads
swamp doctor secrets       # cleartext sensitive global arguments
swamp doctor vaults        # sensitive outputs without a vault, fallback warning
```

- Each ends `OVERALL: PASS|FAIL` or `HEALTHY|UNHEALTHY`. `--json | jq '.overallStatus'` in CI; exit `1` is failure.
- All but `audit` run with `--server`; `--repair` is not interactive remotely.
- Namespace contamination (foreign objects in a shared bucket prefix) hides workflow runs from the catalog. `doctor datastores --repair` deletes foreign objects, rebuilds the index and catalog.
- Account errors (no account, revoked, swamp-club unreachable, both key variables set, collective scope errors) each have a section in the troubleshooting guide.

Sources: https://swamp-club.com/manual/reference/doctor, https://swamp-club.com/manual/how-to/troubleshoot-your-swamp-repo

## Run tracker, locks and audit

```bash
swamp run history [--server <url>]
swamp run doctor
swamp run gc                   # removes finished runs older than its cutoff
swamp datastore lock status
swamp datastore lock release --force [--behavior aws/ec2/my-server]
swamp audit [--hours 24] [--session <id>]    # agent vs direct CLI commands
swamp audit install --user     # record calls from any folder
swamp telemetry stats
```

- The run tracker is per-instance SQLite (`.swamp/run_tracker.db`) with heartbeats. Durable run history is the WorkflowRun files in the datastore.
- A `swamp` command started by a method that needs the lock its parent run holds is refused with `lock_held_by_parent_run` (exit 1), not a wait.

Source: https://swamp-club.com/manual/reference/operational-commands

## OpenTelemetry

Off unless `OTEL_EXPORTER_OTLP_ENDPOINT` is set or an exporter is `console`. OTLP/HTTP only; `/v1/traces` and `/v1/logs` are appended.

```bash
OTEL_TRACES_EXPORTER=console swamp behavior run my-greeter execute --input 'run=echo hello'
OTEL_EXPORTER_OTLP_ENDPOINT=http://localhost:4318 OTEL_SERVICE_NAME=my-infra swamp workflow run my-workflow
OTEL_EXPORTER_OTLP_HEADERS="x-honeycomb-team=your-api-key" OTEL_EXPORTER_OTLP_ENDPOINT=https://api.honeycomb.io swamp ...
swamp workflow run deploy-pipeline --traceparent "00-<trace-id>-<span-id>-01" --tracestate "vendor=value"
```

- Variables: `OTEL_TRACES_EXPORTER` / `OTEL_LOGS_EXPORTER` (`otlp|console|none`), `OTEL_SERVICE_NAME` (default `swamp`), `OTEL_RESOURCE_ATTRIBUTES`, `OTEL_BLRP_USE=1` (batch logs for long-running serve), `TRACEPARENT`, `TRACESTATE`.
- `OTEL_EXPORTER_OTLP_PROTOCOL` is not read; gRPC is not supported.
- Do not combine `console` exporters with `--json`; spans corrupt the JSON.
- Serve and workers propagate trace context across dispatches. `OTEL_*` never ships to workers.

Sources: https://swamp-club.com/manual/how-to/set-up-opentelemetry, https://swamp-club.com/manual/reference/opentelemetry

## Usage telemetry and opting out

One event per CLI invocation: command, duration, outcome, names of behaviors and workflows, registry search queries, scrubbed first error line. Arguments outside a fixed allowlist of name slots are `<REDACTED>`. `swamp data query` predicates are redacted. Events are spooled to disk first. When signed in, the API key goes with the event to whatever endpoint is configured.

Any one opt-out is enough, and none can be undone by another layer:

```bash
swamp config set telemetry.collection disabled   # this user, everywhere; restart serve daemons
export SWAMP_NO_TELEMETRY=1                      # or DO_NOT_TRACK=1, for CI and images
swamp workflow run my-workflow --no-telemetry    # one command
```

```yaml
# .swamp.yaml: everyone in this repo
telemetryDisabled: true
```

- A running serve reads the user setting only at start. The daemon reads the setting of the user who enabled it.
- Telemetry opt-outs do not stop the inbox notice (`SWAMP_NO_INBOX_NOTICE`) or version checks (`SWAMP_NO_UPDATE_CHECK`).
- Point `telemetryEndpoint` / `SWAMP_TELEMETRY_ENDPOINT` only at a collector you run, over `https://`.

Sources: https://swamp-club.com/manual/how-to/turn-off-usage-telemetry, https://swamp-club.com/manual/explanation/usage-telemetry, https://swamp-club.com/manual/explanation/security-model#what-leaves-your-network

## Updates and background autoupdating

```bash
swamp update [--check]
swamp update --setup-auto [--cadence hourly|daily|weekly]    # opt-in, platform-native scheduler
swamp update --setup-auto status | disable
sudo swamp update --setup-auto                               # root-owned binary
swamp config set update.restart-daemons enabled             # restart serve/worker daemons after an update
```

- `swamp update` also refreshes bundled skills in global skill directories that already exist. It does not touch repo-relative skill dirs; run `swamp repo upgrade` per repo.
- Root-owned binaries need `sudo` for every management command; the system scheduler lives in `/Library/LaunchDaemons/club.swamp.autoupdate.plist` (macOS) or a systemd timer/root crontab (Linux), logging to `/var/log/swamp/`.
- With `update.restart-daemons`, workers drain up to 300 s; serve drops clients and hands off the team writer lease. A worker daemon enabled before the stable `--cache-dir` default re-enrolls as a new machine; re-run `swamp worker daemon enable` first.

Sources: https://swamp-club.com/manual/how-to/set-up-background-autoupdating, https://swamp-club.com/manual/reference/repository-configuration#update

## Shell completions

```bash
source <(swamp completions bash)                              # ~/.bashrc
source <(swamp completions zsh)                               # ~/.zshrc
source (swamp completions fish | psub)                        # ~/.config/fish/config.fish
swamp completions powershell | Out-String | Invoke-Expression # $PROFILE, PowerShell 7
```

Completions cover subcommands, flags and behavior names. Source: https://swamp-club.com/manual/how-to/set-up-shell-completions

## swamp-club commands: issue, inbox, invite, subscription

| Command | Use |
|---|---|
| `swamp issue search [query] [--type bug --status open]`, `get <n>`, `edit <n>` | Lab issues from the CLI |
| `swamp issue bug`, `feature`, `security` | File issues; title and body are redacted before sending (secrets, emails, home-dir usernames, IPs, internal hostnames), with a confirmation |
| `swamp inbox`, `swamp inbox read [id]` | Read swamp-club messages and `@mention` notifications; `read` is non-interactive and safe for agents |
| `swamp invite link` | Referral link to stdout |
| `swamp subscription status`, `start` | Plan and billing standing; trials. Linked apps and MCP sign-in need a trial or paid collective |
| `swamp workspace create|import|list|get|remove|promote` | See `reference/serve-and-remote.md` |
| Collective REST API | `/api/v1/collectives`, OpenAPI at `/api/v1/openapi.json` |

Sources: https://swamp-club.com/manual/reference/issue-commands, https://swamp-club.com/manual/reference/inbox-commands, https://swamp-club.com/manual/reference/subscription-commands, https://swamp-club.com/manual/reference/collective-api

## Common mistakes

| Mistake | Fix |
|---|---|
| Running `swamp repo init` in CI without a credential | Set `SWAMP_API_KEY` (collective token) and `SWAMP_SIGNIN_TOKEN` |
| Setting both `SWAMP_API_KEY` and `SWAMP_API_KEY_FILE` | Every command fails; unset one |
| `swamp repo upgrade --tool kiro` to add Kiro | Replaces the list. Pass every tool: `--tool claude --tool kiro` |
| `--tool none --tool claude` | Rejected; `none` must be alone |
| Using `swamp start` as a service | It exits after 10 idle minutes and rotates links; use `swamp serve host` |
| Expecting teammates to read `default` vault secrets after a datastore move | `local_encryption` never syncs; migrate the vault or have each person `vault put` |
| Committing `.swamp/` | Managed `.gitignore` excludes it; commit `.swamp.yaml`, `vaults/`, `extensions/` |
| Passing cloud credentials in datastore `--config` | Use the SDK credential chain (env, profile, SSO, instance role) |
| Large first S3 push "hangs" | Raise `--timeout`; credential failures fail within about 3 s |
| `swamp datastore setup s3` | Removed; `swamp datastore setup extension @swamp/s3-datastore` |
| v3 setup on a repo with data | Use `swamp datastore migrate-v3 rehearse/cutover` |
| `migrate-v3 --server` | Refused; stop serve and run on its host |
| Agent instructions edited inside the managed section | Lost on upgrade; write outside `# BEGIN/END swamp managed section` |
| Claude Code session started above the repo | Repo hook does not run; add the hook to user settings |
| Repo-relative custom `skillsDir` expecting `swamp update` to refresh it | Run `swamp repo upgrade` in each repo, or use a `~/` path |
| `OTEL_TRACES_EXPORTER=console` with `--json` | Corrupts JSON; use an OTLP endpoint |
| Assuming `SWAMP_NO_TELEMETRY=0` re-enables telemetry for a user who opted out | Opt-outs combine; any off wins |
| `SWAMP_DATASTORE` set in the environment, `--datastore` ignored | The env var outranks the flag |
