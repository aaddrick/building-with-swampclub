# swamp serve and remote execution

A map of `swamp serve` (the team control plane), its auth and grants, workers and placement, workspaces and promotion, giga-swamp namespaces and federation. Key commands, fields and gotchas only; follow the links for exhaustive flag lists.

Snapshot 2026-12-20. The live manual wins on conflict: https://swamp-club.com/manual/reference/swamp-serve

## Contents

- [When to run serve](#when-to-run-serve)
- [Architecture in one screen](#architecture-in-one-screen)
- [Start serve: flags, config file, hard refusals](#start-serve-flags-config-file-hard-refusals)
- [TLS and reverse proxies](#tls-and-reverse-proxies)
- [Authentication: token and OAuth](#authentication-token-and-oauth)
- [swamp-club API keys and scopes](#swamp-club-api-keys-and-scopes)
- [Authorization: grants](#authorization-grants)
- [Using a remote serve from the CLI](#using-a-remote-serve-from-the-cli)
- [Webhooks](#webhooks)
- [Dashboard, REST, MCP, linked apps](#dashboard-rest-mcp-linked-apps)
- [Operations: daemon, reload, restart, audit](#operations-daemon-reload-restart-audit)
- [Multi-instance, managed config, team mode](#multi-instance-managed-config-team-mode)
- [Remote execution model](#remote-execution-model)
- [Workers and enrollment tokens](#workers-and-enrollment-tokens)
- [Workflow placement](#workflow-placement)
- [Fan-out jobs](#fan-out-jobs)
- [Failure semantics](#failure-semantics)
- [Worker security](#worker-security)
- [Containers: Docker, Compose, Kubernetes, scale from zero](#containers-docker-compose-kubernetes-scale-from-zero)
- [Workspaces and promotion](#workspaces-and-promotion)
- [Giga-swamp: namespaces and merged repos](#giga-swamp-namespaces-and-merged-repos)
- [Serve federation (preview)](#serve-federation-preview)
- [Common mistakes](#common-mistakes)

## When to run serve

| Need | Use |
|---|---|
| One person, one machine, ad-hoc runs | Local CLI. No serve. |
| Schedules (`trigger.schedule`), webhooks, lifecycle timers/triggers that must fire unattended | `swamp serve` (it owns the scheduler) |
| Several people run the same workflows with different permissions | `swamp serve` with `--auth-mode token` or `oauth` and grants |
| Approval gates that must actually bind | `swamp serve`. A local runner controls the process and can skip a gate. |
| Steps must run on other machines (other arch, network, GPU) | `swamp serve` plus workers |
| A team writes one datastore without each member holding storage credentials | Team mode on a v3 datastore |
| AI apps (Claude, ChatGPT, Codex...) run workflows as a member | `swamp serve --mcp` in `oauth` mode |
| Teams that must not reach each other's secrets | Separate serves under separate OS accounts or machines. Grants and workspaces are not that boundary. |

Source: https://swamp-club.com/manual/explanation/security-model

## Architecture in one screen

- One process holds one repository and exposes it over WebSocket (default `127.0.0.1:9090`), plus HTTP routes.
- Serve is the single source of truth: it owns the datastore, resolves vault secrets, stores definitions, holds the policy snapshot. Clients and workers are stateless.
- By default serve also runs unplaced steps itself (local loopback executor). `--remote-only` turns that off.
- Every Swamp process, serve included, needs a swamp-club.com credential. `token` and `oauth` modes additionally need the `serve:*` scope.
- `swamp auth login` authenticates to swamp-club. `swamp auth server-login --server <url>` authenticates to one serve. They are separate credentials (`auth.json` vs `~/.config/swamp/servers.json`).
- Serve records a usage telemetry event per workflow run and method run it executes.

Source: https://swamp-club.com/manual/explanation/swamp-serve

## Start serve: flags, config file, hard refusals

Hard refusal: `--host` other than `127.0.0.1` / `::1` requires both `--cert-file` + `--key-file` and an `--auth-mode` other than `none`. `--auth-mode none` is the default and deprecated; use `token` even on loopback so local behaves like production.

Key flags (full table: https://swamp-club.com/manual/reference/swamp-serve/serve-flags):

| Flag | Default | Notes |
|---|---|---|
| `--port` / `--host` | `9090` / `127.0.0.1` | |
| `--auth-mode` | `none` (deprecated) | `token` or `oauth` |
| `--admins` | | Principals materialized as `admin` on `access:*` on every start; removing one removes its grant at next start. Recovery path if you lock yourself out. |
| `--grant-reload` | `manual` | `auto` applies grant file changes without review |
| `--grants-file`, `--grants-dir` | | Merged with repo `grants/` |
| `--remote-only` | off | Every step needs placement |
| `--dispatch-env-allow` | unset (ships all of serve's env minus a denylist) | Limit env sent to workers |
| `--reserved-worker-labels` | | Label keys only tokens can grant |
| `--queue-timeout` | `10m` | How long a placed step waits for a worker |
| `--shutdown-drain-timeout` | `30s` | Set pod `terminationGracePeriodSeconds` above this plus about 25 s |
| `--trusted-hosts`, `--trust-proxy` | | Needed behind proxies and for dashboard/MCP sign-in |
| `--dashboard`, `--mcp` | off | |
| `--approve-requires-explicit-grant` | off | Breaks "run implies approve" |
| `--restricted-model-types`, `--restricted-commands` | | Admin-only behavior types (e.g. `command/shell`) or server commands |
| `--max-concurrent-runs` / `--max-concurrent-scheduled-runs` | `100` / `1` | A workflow never overlaps itself on schedule |
| `--datastore-poll-interval` | `30s` | How stale a peer instance can be |
| `--no-schedule`, `--no-lifecycle-timers`, `--no-lifecycle-triggers` | | Turn off unattended firing on this instance |

Config file `.swamp/serve.yaml` (loaded silently if present; `--config <path>` must exist). Precedence: CLI flag > env var > config file > default. Use `version: 2`: unknown keys become hard errors instead of warnings, and federation needs it.

```yaml
# .swamp/serve.yaml
version: 2
port: 8080
host: "0.0.0.0"

auth:
  mode: token
  admins:
    - "user:abc-123"

tls:
  cert-file: /etc/certs/server.crt
  key-file: /etc/certs/server.key

grant-reload: auto
trust-proxy: true
hot-reload: true

trusted-hosts:
  - host.docker.internal

webhooks:
  - route: /hooks/github
    workflow: deploy-on-push
    secret: "@env=WEBHOOK_SECRET"
    scheme: github

triggers:
  nightly-report:
    schedule: "0 6 * * *"
```

- `swamp serve check-config` validates a file. `--upgrade` stamps version 2 (see https://swamp-club.com/manual/how-to/swamp-serve/move-serve-yaml-to-version-2).
- `GET /ready` (no token) is the readiness probe: `200 ready`, `503 not_ready|shutting_down|lead_lost|follower_broken`. `GET /health` stays `200` during shutdown. `GET /api/v1/health` reports components including `remoteOnly` and workers.

Sources: https://swamp-club.com/manual/reference/swamp-serve/serve-flags, https://swamp-club.com/manual/explanation/configuration-layers

## TLS and reverse proxies

Direct TLS:

```bash
openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 \
  -pkeyopt ec_param_enc:named_curve \
  -keyout server.key -out server.crt -days 30 -nodes \
  -subj '/CN=localhost' \
  -addext 'subjectAltName=DNS:localhost,IP:127.0.0.1' \
  -addext 'basicConstraints=critical,CA:FALSE'
swamp serve --cert-file server.crt --key-file server.key     # or SWAMP_SERVE_CERT_FILE / SWAMP_SERVE_KEY_FILE
swamp behavior run <behavior> <method> --server wss://localhost:9090
```

- `CA:FALSE` is required (Deno rejects CA certs as end-entity certs). `ec_param_enc:named_curve` is required with macOS LibreSSL.
- Clients trust private CAs with `--ca-cert` / `SWAMP_CA_CERT`, or `DENO_TLS_CA_STORE`, `DENO_CERT`, `SSL_CERT_FILE`. See https://swamp-club.com/manual/reference/tls-and-proxies.

Reverse proxy (`caddy reverse-proxy --from localhost:9443 --to localhost:9090`): serve stays on loopback. Proxy requirements:

| Requirement | Why |
|---|---|
| Keep WebSocket upgrades and long-lived connections | Clients and workers hold sockets open |
| HTTP/1.1 upstream when re-encrypting | Some releases refuse dashboard sign-in over HTTP/2 (`missing host`) |
| Preserve `Host`, or forward and use `--trust-proxy` | Dashboard sign-in compares origin and authority |
| Preserve `Origin` and `X-Swamp-Dashboard-Origin` | Read directly |
| List the public hostname in `--trusted-hosts` (`host:port` if not 443) | Browser WebSockets and off-loopback Host checks |

Tunnels that need headers (Cloudflare `Tunnel-Token`): set `SWAMP_SERVE_EXTRA_HEADERS="Tunnel-Token: abc123"` on clients.

Sources: https://swamp-club.com/manual/how-to/set-up-tls-for-swamp-serve, https://swamp-club.com/manual/reference/tls-and-proxies

## Authentication: token and OAuth

| Mode | Who logs in | Admins | Pick when |
|---|---|---|---|
| `token` | `swamp access token mint` per user, distributed by an admin | `--admins 'user:paul'` | Air-gapped, small teams, bots, CI |
| `oauth` | Self-service device flow via swamp-club; admission by collective or user list | `--admins swampadmin` (usernames, resolved at start) | Teams on swamp-club; required for MCP sign-in and linked apps |

Token mode:

```bash
swamp serve --auth-mode token --admins 'user:paul'
swamp access token mint paul-token --principal user:paul            # 30 days default
swamp access token mint ci-token --principal user:ci --duration 7d
swamp access token reveal paul-token                                 # plaintext lives in a vault
swamp auth server-login --server wss://swamp.example.com --token 'paul-token.<secret>'
swamp access token list | revoke <name> | rotate <name>
```

- Transports on the WebSocket upgrade, in priority order: `Authorization: Bearer <name>.<secret>`, `Sec-WebSocket-Protocol: bearer.<name>.<secret>` (browsers), `?token=` (leaks into logs; avoid).
- 401 reasons: `expired`, `revoked`, `secret-mismatch`, `invalid-principal`, `no-definition`, `invalid-format`, `vault-error`.
- Token secrets live in the `_token-secrets` control-plane vault whose key is, by default, stored in the datastore. Anyone who can read a shared datastore can decrypt every server token. Move the key: https://swamp-club.com/manual/how-to/swamp-serve/keep-token-secrets-key-outside-datastore

OAuth mode:

```bash
swamp serve --auth-mode oauth --admins swampadmin --allowed-collectives acme-corp
swamp serve --auth-mode oauth --admins swampadmin --allowed-users alice,bob
swamp auth server-login --server wss://swamp-serve.example.com       # device flow
```

- At least one of `--allowed-collectives` / `--allowed-users`.
- First start registers an OAuth client. Interactive device grant without `SWAMP_API_KEY`. Headless when `SWAMP_API_KEY` carries `oauth:manage` + `serve:*`.
- A client registered interactively belongs to a person, not a collective. Linked apps and MCP need a collective-owned client: start with a collective API key (headless). Otherwise link starts answer `409 links_require_collective_client`.
- Pin a client across recreated instances with `--oauth-client-id` and `--oauth-client-secret-file`. With an id set, serve never registers and refuses to start without the secret.
- `--oauth-client-name` gives a stable name in Kubernetes (default `swamp-serve-{repoName}-{hostname}`).
- Collectives are the admission gate; grants are authorization. `idp-group:<name>` matches SSO groups, not collectives. Memberships refresh every `--group-refresh-interval` (default `4h`); a provider 401 revokes at once, transient errors keep the last state.

Okta SSO (SAML) for swamp-club: attribute statements `email`, `displayName`, and a group attribute named exactly `groups` (Basic format, filter e.g. `^swamp-.*`). Those become `idp-group:` subjects. Group sync is login-time only; one email domain per connection. https://swamp-club.com/manual/reference/okta-sso

Sources: https://swamp-club.com/manual/how-to/swamp-serve/set-up-token-auth, https://swamp-club.com/manual/how-to/swamp-serve/set-up-oauth-auth, https://swamp-club.com/manual/how-to/swamp-serve/deploy-headless-oauth

## swamp-club API keys and scopes

| Type | Prefix | Acts as | Use for |
|---|---|---|---|
| Personal key | `swamp_` | You, all your collectives, all scopes implicitly | Interactive CLI (`swamp auth login`), personal scripts |
| Collective token | `swamp_org_` | The collective only, explicit scopes | CI/CD, serve instances, shared tooling, service accounts |

Credential precedence: `--club-api-key-file` (serve only) > `SWAMP_API_KEY_FILE` > `SWAMP_API_KEY` > `auth.json`. The two env vars are mutually exclusive.

Scopes that gate team features: `serve:*` (token/oauth serve), `oauth:manage` (headless OAuth registration and name lookup), `datastore:*` (external datastores), `vault:*` (non-local vaults), `tokens:mint` (service self-rotation), plus `extensions:push|promote|lifecycle`. Every collective token holds `extensions:read`.

```bash
swamp auth token create --collective myorg --scopes 'serve:*,oauth:manage' --ttl 30d
```

- A collective token comes with a signin token, shown once. Store it as `SWAMP_SIGNIN_TOKEN` beside `SWAMP_API_KEY` so CI and containers run when swamp-club.com is unreachable.
- With `tokens:mint` as `SWAMP_API_KEY`, a service mints short-lived child tokens (must use `--ttl`; children cannot mint).

Sources: https://swamp-club.com/manual/explanation/api-key-scoping, https://swamp-club.com/manual/reference/api-key-authentication, https://swamp-club.com/manual/how-to/authenticate-with-api-keys

## Authorization: grants

Default deny. Deny always wins. `admin` on `access:*` is superuser.

| Part | Values |
|---|---|
| Subjects | `user:<id>`, `group:<name>` (local), `idp-group:<name>` (SSO), `collective:<slug>`, `service:scheduler`, `service:webhook`, `service:lifecycle-timer`, `service:lifecycle-trigger`; `username:<name>` in oauth grant files |
| Actions | `run`, `read`, `write`, `approve`, `signal`, `tag`, `admin` |
| Resources | `workflow:@acme/*`, `behavior:hello` (stored as `model:hello`), `data:*`, `vault:prod-*`, `access:*`, `access:audit`, `access:swamp/federation`, `access:swamp/worker-token-rotate/<name>` |
| Conditions | CEL `--when 'tags.env == "staging"'` (cost limits apply) |
| Methods | `methods: [read, list]` limits a grant to behavior methods or vault verbs |

Implications to know: `run` implies `approve` (unless `--approve-requires-explicit-grant`), `run` implies `signal`, `write` implies `tag`. A `run` grant on a workflow covers the steps it reaches unless `--steps-require-explicit-grant`.

Grant file (preferred, reviewable, in `grants/`):

```yaml
# grants/platform.yaml
grants:
  - subject: "user:adam"
    effect: allow
    actions: [run, read]
    resource: "workflow:@acme/*"
  - subject: "group:ops"
    effect: allow
    actions: [run, read, write]
    resource: "behavior:*"
    condition: 'tags.env == "staging"'
  - subject: "user:monitor"
    effect: allow
    actions: [run]
    resource: "behavior:@acme/my-behavior"
    methods: [read, list]
```

`subjects:` / `resources:` lists (up to 100 each) expand into one grant per pair.

CLI:

```bash
swamp access grant create --subject group:release-managers --allow approve --on 'workflow:@acme/deploy-*' --server wss://swamp.example.com
swamp access grant create --subject group:developers --deny approve --on 'workflow:@acme/deploy-*' --server wss://swamp.example.com
swamp access group create|add-member|remove-member|list|list-idp|members
swamp access can-i [--action run --on workflow:@acme/deploy]      # your own permissions
swamp access check --subject user:x --action read --on vault:erp   # admin: explain a decision
swamp access reload                                                # apply staged grant files (manual mode)
```

- Separation of duties: grant `approve` without `run` to approvers, deny `approve` to runners, or start serve with `--approve-requires-explicit-grant`.
- Vault scope in runs is covered in `reference/vaults.md` (vault grants and workflow `vaults:` lists).
- Grant changes made through serve rebuild the snapshot before replying. Peers pick them up within one `--datastore-poll-interval`.

Sources: https://swamp-club.com/manual/reference/swamp-serve/authorization, https://swamp-club.com/manual/reference/swamp-serve/access-commands, https://swamp-club.com/manual/how-to/swamp-serve/real-world-scenarios

## Using a remote serve from the CLI

Most commands take `--server <url>` (env `SWAMP_SERVE_URL`) and `--token` / `--token-file` (env `SWAMP_SERVER_TOKEN`, `SWAMP_SERVER_TOKEN_FILE`), falling back to the stored `server-login` credential.

```bash
export SWAMP_SERVE_URL=wss://swamp.example.com
swamp behavior run hello execute --input 'run=echo hi'
swamp data query 'behaviorName == "hello" && name == "result" && version == 1' --single
swamp workflow run remote-demo --server ws://localhost:9090
swamp vault put my-secrets api-key --server wss://swamp.example.com
```

Offline work against a team serve: take a behavior lease while online (`swamp behavior lease acquire my-server --for 8h`); writes queue in an outbox and flush on the next writing command; settle with `swamp datastore quarantine accept|discard <id>`. https://swamp-club.com/manual/how-to/swamp-serve/work-offline-against-swamp-serve

Source: https://swamp-club.com/manual/how-to/swamp-serve/run-commands-on-a-remote-server

## Webhooks

```bash
swamp serve --webhook '/hooks/github:on-push:@env=GITHUB_WEBHOOK_SECRET'
# '<route>:<workflow>:<secret>[:<scheme>[:<header>[:<prefix>]]]'
```

- Schemes: `github` (default), `linear`, `stripe`, `slack`, `jira`, `generic` (custom header and prefix). Extensions can add schemes (e.g. `@swamp/telegram`).
- Secret sources: `@env=VAR`, `@file=/path`, `@vault=<vault>:<key>`, or a literal (leaks into `ps`; avoid). An unresolvable secret stops startup unless `optional: true` (serve.yaml only).
- Route files: one route per YAML in `webhook-routes/`, routes under `/hooks/`, reloaded on `swamp serve reload` or polled with `--webhook-routes-poll`.
- `webhook.body`, `webhook.headers` (lowercased, signature headers stripped), `webhook.route` exist only in the workflow's `trigger.inputs`. Map them to inputs; steps read `inputs.<name>`. A `webhook.*` reference in a step fails with `Unknown variable: webhook`.

```yaml
trigger:
  inputs:
    action: "${{ webhook.body.action }}"
    event: '${{ webhook.headers["x-github-event"] }}'
```

- Payloads are inert data. Expressions inside them never evaluate.
- Webhook runs act as `service:webhook`. Pair a webhook with a cron `trigger.schedule` sweep to catch missed deliveries.

Sources: https://swamp-club.com/manual/reference/swamp-serve/webhooks, https://swamp-club.com/manual/explanation/swamp-serve#webhooks-and-event-driven-workflows

## Dashboard, REST, MCP, linked apps

| Surface | Turn on | Notes |
|---|---|---|
| Serve dashboard | `--dashboard`, `dashboard: true`, `SWAMP_DASHBOARD=true` | `http://<host>:<port>/dashboard`. Runs, schedules, webhooks, workers map, approvals. `daemon enable` lacks `--dashboard`; use the config file. |
| Local dashboard | `swamp dashboard` or `swamp start` | No serve needed; one-time page token; one repo |
| REST | always | `GET /`, `/health`, `/ready`, `/api/v1/health`, `/api/v1/health/stream` (SSE), `POST /api/v1/cancel/:type/:id`, `/internal/runs` with `--enable-internal-api` |
| MCP | `--mcp` / `mcp: true` / `SWAMP_MCP=true` | Refused under `--auth-mode none`. In oauth, list apps under `mcp-oauth.clients` (`builtin: claude`, `claude-code`, `codex`, `antigravity`, `chatgpt`). Route `/mcp`, `/.well-known/`, `/oauth/` through the proxy. |
| Linked apps (chat bots) | Build an integration | Needs a collective-owned OAuth client and a trial or paid plan (`links_require_plan`) |

MCP rules an agent should know:

- An app's reach is the member's grants intersected with the app's ceiling. The default ceiling names only workflows; data reads and behavior runs need an opt-in. Vaults are never in a ceiling.
- Workflows carry `guidance` for agents; apps are told to read it.
- An app can approve a gate if its user can. A self-approval deny for users or local groups is the only rule that holds everywhere.
- Behind a serve host, the root workspace answers at `<host>/mcp`; others at `<host>/w/<name>/mcp` with serve tokens only.

Linking (from the member's side): a one-time link valid 10 minutes, approved on swamp-club. Never approve a link someone else sent you; the approver becomes the linked person.

Sources: https://swamp-club.com/manual/reference/swamp-serve/dashboard, https://swamp-club.com/manual/reference/swamp-serve/rest-api, https://swamp-club.com/manual/how-to/swamp-serve/connect-ai-apps-over-mcp, https://swamp-club.com/manual/explanation/linking-an-app-to-swamp-serve

## Operations: daemon, reload, restart, audit

```bash
swamp serve daemon enable [--user] [--port 8080 ...]   # launchd / systemd / Windows; experimental
swamp serve daemon status | disable
swamp serve reload                                      # SIGHUP via .swamp/serve.pid
swamp serve reload --server <url>                       # admin; prints the report
swamp audit log --server <url> [--follow]               # needs admin on access:audit
```

- The daemon gets only its flags and `serve.yaml`, never the enabling shell's environment. Put `SWAMP_*` settings in flags or the file.
- Reload re-reads extensions, the trust list and `serve.yaml`. Each changed setting reports as applied, needs restart, or pinned by a startup flag/env var. `federation`, `reuse-port`, `reserved-worker-labels` need restarts.
- Planned restart: serve drains running steps (`--shutdown-drain-timeout`), parks runs at a step boundary, and the next process continues them under the same id. Linux `--reuse-port` lets a new serve start beside the old one. https://swamp-club.com/manual/how-to/swamp-serve/restart-without-dropping-work
- After a crash, only runs whose interrupted steps have a `guard` continue automatically. Others settle as `interrupted`. `autoContinue: false` opts a workflow out.
- Serve audit log needs an `audit` block in `serve.yaml`. It is separate from the repo command audit in `.swamp/audit`. Keep the audit store apart from the datastore. https://swamp-club.com/manual/reference/swamp-serve/audit-actions

## Multi-instance, managed config, team mode

| Setup | Mechanism | Read |
|---|---|---|
| Several serves on one S3/GCS datastore behind a load balancer | HA auto-detected from the datastore; heartbeats (`30s`), stale TTL (`90s`, at least 2x heartbeat), reconciliation (`60s`); dead peer's runs claimed within about 150 s | https://swamp-club.com/manual/how-to/swamp-serve/run-multi-instance-deployment |
| Shared definitions across instances | `swamp datastore config migrate` sets `managedConfig: true`; definitions, workflows, vault configs and the extension lockfile live in the datastore; ConfigPoller every 30 s | https://swamp-club.com/manual/how-to/swamp-serve/enable-managed-config |
| Team writes one v3 datastore through serve | `swamp datastore config migrate`, then `swamp datastore claim --address https://swamp.example.com`, then `swamp serve --address ...`; members only `swamp auth server-login` | https://swamp-club.com/manual/how-to/swamp-serve/set-up-team-mode |
| v3 team on Kubernetes | Leader holds a 15 s writer lease; followers forward writes; each node needs `--advertise-address` | https://swamp-club.com/manual/how-to/swamp-serve/run-a-v3-team-on-kubernetes |

- `--detach-runs` is deprecated and does nothing.
- On v3 managed config, a stale edit is refused with `config_edit_conflict`; on v2 last writer wins.
- Team-mode failover pauses writes 15 to 40 s; refused writes exit `75` (`datastore_v3_offline_lease_required`) and are safe to retry.
- Upgrade a team: flush offline work, upgrade followers, then the leader, then members' CLIs.

## Remote execution model

- The orchestrator (serve) owns datastores, vaults, definitions and runs. Workers dial out over WebSocket (control) plus HTTP/2 (data plane). The orchestrator never reaches into the worker's network.
- Workers are stateless and disposable. Every capability (`context.queryData()`, vault resolution, definition lookup) is proxied through the orchestrator.
- `context.runModel()` is not available on workers: it returns `{ ok: false }`. Put such steps on the orchestrator.
- Serve's whole environment ships with every dispatch by default and overrides the worker's (on AWS, `AWS_ROLE_ARN` and `AWS_WEB_IDENTITY_TOKEN_FILE` replace the worker's). Use `dispatch-env-allow` to keep workers' own cloud identity and pass secrets with `vault.get()`.

```yaml
# serve.yaml
dispatch-env-allow: [DEPLOY_ENV, AWS_REGION]   # [] ships nothing
```

Sources: https://swamp-club.com/manual/explanation/remote-execution, https://swamp-club.com/manual/reference/swamp-serve/serve-flags#dispatch-environment

## Workers and enrollment tokens

First worker, from the tutorial:

```bash
swamp worker token create build-node --duration 1h            # printed once; stored in _token-secrets
swamp serve
swamp worker connect ws://localhost:9090 --token <token> --cache-dir /tmp/swamp-worker
swamp workflow run remote-demo --server ws://localhost:9090
```

```yaml
jobs:
  - name: build
    steps:
      - name: echo-on-worker
        target: build-node
        task:
          type: behavior
          behavior: remote-echo
          methodName: execute
```

Token types and lifecycle:

| Item | Rule |
|---|---|
| States | `unused` -> `enrolled` -> `expired`; `revoked` from either. Expired and revoked are terminal. |
| Single token | Binds to one machine via `machine-id` in `--cache-dir` |
| Fleet token | `--max-enrollments <n|unlimited>`; workers named `<token>-<8hex>`, auto label `fleet=<token>` |
| Expiry | Hard deadline from creation, not enrollment. All bound workers are cut off at once, no grace. |
| Rotation | `swamp worker token rotate <name> [--server]` keeps name, bindings, labels; old secret keeps working until its own expiry (clamped). A second rotation retires the predecessor at once. |
| Lost rotation output | `swamp worker token reveal <name>` (admin on `access:*`). Do not rotate again. |
| Revoke | `swamp worker token revoke <name> --server` cuts off at once; locally it takes up to about 30 s |

```bash
swamp worker token create gpu-fleet --duration 7d --max-enrollments 10 --label fleet=gpu-fleet
swamp worker connect wss://orch:9090 --token-file /run/secrets/worker-token \
    --server-token-file /run/secrets/server-token \
    --label env=ci --label arch=arm64 --cache-dir /var/lib/swamp-worker --concurrency auto
swamp worker list [--all] | queue | verify | prune
swamp worker daemon enable | status | disable
```

- `--token` is the enrollment token; `--server-token` authenticates the WebSocket when serve runs in token mode. Prefer the `*-file` forms.
- Env equivalents: `SWAMP_ORCHESTRATOR_URL`, `SWAMP_WORKER_TOKEN(_FILE)`, `SWAMP_SERVER_TOKEN(_FILE)`, `SWAMP_WORKER_LABELS`, `SWAMP_WORKER_CACHE_DIR`, `SWAMP_WORKER_CONCURRENCY`, `SWAMP_WORKER_MAX_DISPATCHES`, `SWAMP_WORKER_IDLE_TIMEOUT`, `SWAMP_CA_CERT`.
- A worker reading its token from a file writes rotated tokens back. One given the token inline holds it in memory only; update the source (Kubernetes Secret, Compose, CI store) by hand.
- Workers need no swamp-club credential of their own; they pass the account check via the serve that enrolls them.
- Exit 0 = intentional drain (signal, `--max-dispatches`, `--idle-timeout`). Non-zero = failure; restart may help.

Sources: https://swamp-club.com/manual/tutorials/remote-execution, https://swamp-club.com/manual/reference/remote-execution/enrollment-tokens, https://swamp-club.com/manual/reference/remote-execution/worker-commands, https://swamp-club.com/manual/explanation/worker-fleets

## Workflow placement

Fields, settable at workflow, job or step level (inherit per field; `labels: {}` clears):

| Field | Matches |
|---|---|
| `target` | Worker name or instance UUID (not together with `labels` on one step) |
| `labels` | Workers whose labels are a superset |
| `platform` | `linux`, `darwin`, `windows` |
| `queueTimeout` | Seconds to wait for a match; `0` = forever. Server default `--queue-timeout` 10m (one table on the placement page says 60s; the flag reference and failure-semantics page say 10m). |
| `affinity` (workflow/job only) | Pin all placed steps in scope to the first worker picked |
| `writes: true` (step) | Force write-bearing classification for steps with external side effects |

```yaml
name: deploy-pipeline
labels:
  pool: gke
  fleet: platform-fleet-v3
jobs:
  - name: build
    steps:
      - name: compile
        task: { type: behavior, behavior: builder, methodName: run }
  - name: report
    labels: {}            # runs on the orchestrator
    steps:
      - name: summarize
        task: { type: behavior, behavior: reporter, methodName: run }
```

- No effective placement = runs on the orchestrator. Under `--remote-only` it fails immediately. Run `swamp workflow validate` to catch it.
- Selection is least-loaded among matches.
- A nested `workflow` step passes its placement and affinity pin to the child. On serve with workers, an unplaced child of a placed parent runs on the parent's worker. Use `placement: own` on the calling step or `labels: {}` in the child to keep it on serve.
- Affinity: use for shared node-local files, GPU memory, caches, per-node licenses. If the pinned worker disconnects, pending steps fail with `WorkerAffinityLostError` (resume after reconnect). It serializes work onto one worker.

Source: https://swamp-club.com/manual/reference/remote-execution/workflow-placement

## Fan-out jobs

| Goal | Use |
|---|---|
| Steps on one matching worker | placement on the job |
| A job on every matching worker | `fanOut` on the job |
| Loop over data | `forEach` on a step |
| Staged rollout with failure budget and human gates | `fanOut` with `rollout` |

```yaml
jobs:
  - name: patch
    labels:
      role: web
    queueTimeout: 600
    fanOut:
      offline: wait          # wait | skip | fail
      minWorkers: 2
      jitter: 120
      rollout:
        batches: [1, "25%", "100%"]   # last must be "100%"; first is the canary
        maxFailures: 1
        approve: [plan, canary]
```

- Runs only through `swamp serve`. The plan (members, batches, budget) is fixed at job start; resume reuses it and runs held lanes.
- Lanes record steps as `step[worker]`; `self.worker` is available in lanes.
- `forEach` over workers is not a substitute: its instances land on whichever matching workers are free.

Source: https://swamp-club.com/manual/reference/remote-execution/fan-out

## Failure semantics

| Event | Result |
|---|---|
| Control socket drops | Worker reconnects (unless `--no-reconnect`); registration and in-flight dispatches held for a grace window |
| Grace expires, step wrote nothing | Re-dispatched from the start |
| Grace expires, step is write-bearing (`writeResource` happened, or `writes: true`) | Failed, never re-dispatched |
| No matching worker | Queued until match or queue timeout; timeout is an ordinary step failure |
| Cancel while connected | Cooperative stop at next safe point |
| Cancel while disconnected | Best effort; a late result is rejected as stale |
| Orchestrator restarting | Worker retries refused/502/503/504 for up to 5 min, backoff 1 to 30 s |
| Drain (SIGTERM, max-dispatches, idle-timeout) | Finish in-flight, reject new (`worker_draining`), exit 0 |

Mark steps that call external APIs, `kubectl`, or SSH with `writes: true` so a disconnect never double-applies them.

Source: https://swamp-club.com/manual/reference/remote-execution/failure-semantics

## Worker security

- A worker sees: the step's code and inputs, the secrets the step references, serve's environment (unless limited), and any run data or definition by query.
- A worker never sees: vault or datastore configuration, Swamp's own records (tokens, grants, workers, leases), secrets a workflow step does not reference.
- Reverse trust: connecting a worker to an orchestrator URL gives that URL code execution on the worker. Treat it like a CI runner registration.
- Use `wss://`. Keep enrollment tokens short (hours, not weeks). Mint fleet tokens with `--label fleet=<name>` and start serve with `--reserved-worker-labels fleet` so a leaked token cannot claim another fleet's work. Run workers as a non-root service account. Restrict `--cache-dir` permissions. Revoke with `--server` on decommission.
- The `machine-id` is client-asserted. It stops accidental reuse, not a malicious token holder.

Source: https://swamp-club.com/manual/reference/remote-execution/security

## Containers: Docker, Compose, Kubernetes, scale from zero

| Platform | Key settings |
|---|---|
| Docker | `debian:bookworm-slim` + `tini` + install script; `ENTRYPOINT ["/usr/bin/tini", "-s", "--", "swamp"]`; cert SAN includes `host.docker.internal`; serve needs `--trusted-hosts host.docker.internal` |
| Compose | `command: ["worker", "connect"]`, `stop_grace_period: 5m`, `restart: on-failure`, `docker compose up -d --scale worker=5`; on Linux Docker Engine add `extra_hosts: ["host.docker.internal:host-gateway"]` |
| Kubernetes | Use `args` not `command` (keep `tini`), `terminationGracePeriodSeconds: 300`, tokens from Secrets via `SWAMP_WORKER_TOKEN` / `SWAMP_SERVER_TOKEN`, memory request about 1Gi (each dispatch spawns a child) |
| Scale from zero | Submit work to an empty pool; steps queue; dispatch is immediate on enrollment; set `queueTimeout: 0` when an external autoscaler guarantees a worker |

- Grace periods of 300 s, not 30 s, so a long method is not killed mid-step.
- Workers can start before the orchestrator and ride out serve restarts.
- Supply = `swamp worker list`, demand = `swamp worker queue`. Swamp does not autoscale; feed these to your autoscaler.
- For orchestrators older than `v20261008.183339.0-sha.231eda34` or Alpine-based images, give workers their own `SWAMP_API_KEY` and `SWAMP_SIGNIN_TOKEN`.

Sources: https://swamp-club.com/manual/how-to/worker-fleets/docker-compose, https://swamp-club.com/manual/how-to/worker-fleets/kubernetes, https://swamp-club.com/manual/how-to/worker-fleets/scale-from-zero, https://swamp-club.com/manual/how-to/worker-fleets/rotate-enrollment-tokens

## Workspaces and promotion

A workspace is a registered repo (registry at `<config dir>/workspaces.json`). `swamp start` and `swamp workspace` share it.

```bash
swamp workspace create hello-ops [--path <dir>]
swamp workspace import <path>
swamp workspace list | get <name> | remove <name>
swamp behavior search --all-workspaces
swamp serve host                          # serves every registered workspace at /w/<name>; root is host-root
```

Promotion (experimental, solo laptop -> shared serve host). Requires `export SWAMP_EXPERIMENTAL_PROMOTION=1`.

```bash
swamp auth server-login --server https://serve.acme.internal
swamp workspace promote edge-dns --server https://serve.acme.internal --dry-run
swamp workspace promote edge-dns --server https://serve.acme.internal
printf '%s' "$VALUE" | swamp vault put cf-creds CF_API_TOKEN --server https://serve.acme.internal/w/edge-dns
swamp workflow schedule resume sync-dns --server https://serve.acme.internal/w/edge-dns
```

| Sent | Not sent |
|---|---|
| Extensions (name + pinned version; server pulls from registry) | Data, runs, outputs |
| Vault names and types (empty) | Secret values |
| Behaviors (full definition) | Schedule state; access records, `grants/`, `serve.yaml`, webhooks, trusted collectives |
| Workflows (new schedules arrive paused) | Removals, YAML comments |

- Refused: extensions not from the registry or not pinned with a matching checksum, duplicate names, local copy out of sync with the datastore.
- Held back: a behavior whose sensitive argument is not one bare `${{ vault.get(vault, KEY) }}`.
- Not detected: a literal secret in a workflow step's inputs. It is sent. Use vault references there too.
- Three digests (local, last sent, server) decide each item. Server-side edits are reported, not overwritten. Conflicts are sent only with `--send <kind:name>`.
- Promoting to a local `swamp serve host` needs `--name <other>`, because the host already serves your folder under its own name.
- Workspaces on one host share the OS user and the host's environment. Per-workspace credentials go in `.swamp/serve.env`. They are not a boundary against hostile code.

Sources: https://swamp-club.com/manual/reference/workspace-commands, https://swamp-club.com/manual/explanation/workspace-promotion, https://swamp-club.com/manual/tutorials/promote-your-first-workspace

## Giga-swamp: namespaces and merged repos

A namespace is a provenance label on data in a shared datastore. It is not isolation: every namespace can read every other. Secrets and vault bundles stay repo-local.

```bash
swamp datastore namespace set infra
swamp datastore namespace migrate [--reverse] [--yes]     # moves data to .swamp/<ns>/data/
swamp datastore namespace list [--json]
swamp datastore namespace unset [--migrate --yes]
swamp datastore catalog pull --namespaces infra,security  # foreign catalog; no TTL, pull when needed
```

Merge two solo repos onto one bucket:

```bash
# repo A
swamp datastore setup extension @swamp/s3-datastore --namespace infra \
    --config '{"bucket":"shared-bucket","prefix":"swamp","region":"us-east-1"}'
# repo B
swamp datastore setup extension @swamp/s3-datastore --namespace compute --skip-migration \
    --config '{"bucket":"shared-bucket","prefix":"swamp","region":"us-east-1"}'
swamp datastore sync --push
```

Cross-namespace CEL:

```yaml
vpc_id: "${{ data.latest('infra:my-vpc', 'result').attributes.vpcId }}"
any_ns: "${{ data.latest('*:my-vpc', 'result').attributes.vpcId }}"     # errors if ambiguous
infra_vpcs: "${{ data.query('ns == \"infra\" && modelName == \"my-vpc\"') }}"
```

- Point lookups default to your own namespace; `data.query()` defaults to all. The predicate field is `ns` (CEL reserves `namespace`).
- v1 limits: workflow steps cannot run behaviors in other namespaces; GC is per namespace; foreign catalog goes stale.

Sources: https://swamp-club.com/manual/explanation/giga-swamp, https://swamp-club.com/manual/how-to/giga-swamp/merge-repos, https://swamp-club.com/manual/how-to/giga-swamp/query-across-namespaces

## Serve federation (preview)

One serve (hub) records what member serves report: version, config fingerprint, instances, worker counts. It changes nothing on members, shares no repos, runs or data. Needs Swamp 20261129.160739.0 or later and `serve.yaml` version 2 everywhere.

```yaml
# hub serve.yaml
version: 2
federation:
  role: hub
  name: central
```

```bash
swamp serve member token create edge-1 [--duration 2h]   # on the hub; single use, 1 h default, max 30 d
swamp serve hub join https://hub.example.com --token-file join-token.txt   # on the member
swamp serve member list | token list | token revoke edge-1
swamp extension pull @swamp/serve-hub && swamp app approve @swamp/serve-hub --yes
```

- Members pull: an HTTPS check-in every 30 s; the hub never calls a member. A down hub never blocks a member.
- The fingerprint is an allowlist: no hostnames, IPs, paths, usernames, grants or secrets.
- `federation` is read at startup only; reload reports it as needing restart.
- Shares (e.g. `@swamp/instance-sbom/sbom`) are opt-in on both sides via `federation.share` on the member and an installed extension on the hub.
- Access: `access:swamp/federation`.

Sources: https://swamp-club.com/manual/explanation/serve-federation, https://swamp-club.com/manual/reference/swamp-serve/federation, https://swamp-club.com/manual/tutorials/see-several-serves-from-one-hub

## Common mistakes

| Mistake | Fix |
|---|---|
| `--host 0.0.0.0` without TLS and auth | Serve refuses. Add `--cert-file`/`--key-file` and `--auth-mode token|oauth` |
| Developing against `--auth-mode none` | Deprecated, and grants behave differently. Use `token` locally too |
| Expecting a local run to honor an approval gate | Gates bind only serve-driven runs |
| Expecting grants or workspaces to isolate hostile teams | Use separate serves under separate OS accounts or machines |
| Webhook secret as a literal flag value | `@env=`, `@file=` or `@vault=` |
| Reading `webhook.body` in a step | Map in `trigger.inputs`, read `inputs.<name>` |
| `run` grant given, expecting no self-approval | Deny `approve` or set `--approve-requires-explicit-grant` |
| Interactive OAuth bootstrap, then trying MCP or linked apps | Needs a collective-owned client: headless start with a collective API key |
| Datastore readers on a shared bucket | They can decrypt server tokens; move the token-secrets key to a vault |
| Worker without `--cache-dir` | New identity each restart; a single-machine token then refuses it |
| Long-lived enrollment tokens | Hours, not weeks; rotate before expiry; `reveal` if output lost, never rotate twice |
| Unbound fleet labels | `--label fleet=<name>` on the token and `--reserved-worker-labels fleet` on serve |
| Cloud credentials in serve's env shipped to every worker | `dispatch-env-allow` |
| Step calls an external API from a worker and the socket drops | Add `writes: true` so it fails instead of re-running |
| `context.runModel()` in a step placed on a worker | Returns `{ ok: false }`; run that step on the orchestrator |
| Missing placement under `--remote-only` | `swamp workflow validate`; add `target`/`labels`/`platform` |
| `affinity: true` without placement | No-op with a warning |
| Grace period 30 s on worker pods | 300 s (`stop_grace_period: 5m`, `terminationGracePeriodSeconds: 300`) |
| `command:` in the worker pod spec | Use `args:` so `tini` reaps step processes |
| Promote with literal secrets in workflow step inputs | They are sent. Use `vault.get()` |
| Resuming a promoted schedule before filling vaults | Fill the host vaults first, then `swamp workflow schedule resume` |
| Treating namespaces as access control | They are provenance labels; all namespaces are readable |
| `daemon enable` relying on shell env vars | Pass flags or put settings in `serve.yaml` |
