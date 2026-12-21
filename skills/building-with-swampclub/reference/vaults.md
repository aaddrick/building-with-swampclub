# Vaults

Where Swamp secrets live, how definitions and workflows read them, and how they stay out of data, logs and YAML.

Snapshot 2026-12-20. The live manual wins on conflict: https://swamp-club.com/manual/reference/vaults

## Contents

- [Model in one screen](#model-in-one-screen)
- [Files and per-machine storage](#files-and-per-machine-storage)
- [Choose a vault type](#choose-a-vault-type)
- [Store, list, inspect, read](#store-list-inspect-read)
- [Reading secrets in definitions and workflows](#reading-secrets-in-definitions-and-workflows)
- [Secrets and inputs: what leaks](#secrets-and-inputs-what-leaks)
- [Shell steps: environment variable mounting](#shell-steps-environment-variable-mounting)
- [Sensitive fields and where they land](#sensitive-fields-and-where-they-land)
- [Secrets in child processes, serve and workers](#secrets-in-child-processes-serve-and-workers)
- [Vault scope: grants and `vaults:` lists](#vault-scope-grants-and-vaults-lists)
- [Refresh hooks (short-lived credentials)](#refresh-hooks-short-lived-credentials)
- [AWS SSO](#aws-sso)
- [Audit trail](#audit-trail)
- [Migrate a vault](#migrate-a-vault)
- [Doctor checks](#doctor-checks)
- [Security model as it applies to secrets](#security-model-as-it-applies-to-secrets)
- [Common mistakes](#common-mistakes)

## Model in one screen

- A vault is a named secret backend. Config is a git-tracked YAML file under `vaults/{type}/{id}.yaml`. Secret values never live in YAML.
- `swamp repo init` creates a `local_encryption` vault named `default` and sets `defaultVault: default` in `.swamp.yaml`, unless you pass `--no-vault`.
- Read a secret with `${{ vault.get(<vault>, <key>) }}`. Resolution is deferred to run time, so the vault and key must exist when the method or step runs, not when you validate.
- Values read through `vault.get()` are redacted as `***` in data, logs and terminal output.
- Behavior output fields marked sensitive are written to a vault automatically. Persisted data keeps a `vault.get()` reference instead of the value.
- Swamp does not sandbox code. A vault protects values at rest and in records. It does not stop a step that prints or encodes a secret on purpose.

Source: https://swamp-club.com/manual/reference/vaults, https://swamp-club.com/manual/tutorials/storing-secrets

## Files and per-machine storage

```
vaults/
  local_encryption/
    0dd4c691-0b7b-4fae-9741-31e96a4efc69.yaml   # tracked in git

.swamp/secrets/
  local_encryption/
    default/
      .key                                       # never synced, never in git
      api-key.enc
```

Vault config fields:

```yaml
id: 0dd4c691-0b7b-4fae-9741-31e96a4efc69
name: my-secrets          # lowercase letter first, then [a-z0-9-]; unique in the repo
type: local_encryption
config:
  auto_generate: true
createdAt: "2026-04-07T16:59:59.039Z"
auditReads: true          # optional, default false
```

`local_encryption` secrets are always per machine. They are excluded from datastore migration and sync on every backend (filesystem, S3, GCS, extension datastores). Consequences:

- A clone starts with an empty `default` vault and generates its own key on first write.
- A sensitive output a behavior stored in `default` on machine A cannot be read on machine B.
- A `local_encryption` vault seeded on a `swamp serve` pod stays on that pod.
- This gives "shared workflow, per-user credentials": teammates share the vault definition and each runs `swamp vault put` locally.
- When a team needs the same values, migrate the vault to a cloud provider. `swamp datastore setup extension` warns when `defaultVault` is a `local_encryption` vault.

Leftover storage: `vault create local_encryption <name>` and `vault migrate --to-type local_encryption` refuse if `.swamp/secrets/local_encryption/<name>/` already holds a key or secrets from an earlier vault of that name. Restore the old config file to keep them, or delete the directory to start empty.

Encryption: AES-GCM, 256-bit key, PBKDF2-SHA-256 with 100,000 iterations, random IV and salt per secret. Directory mode `700`, `.key` and `.enc` files `600`. A wider `.key` still works but logs a warning with the `chmod 600` fix.

Source: https://swamp-club.com/manual/reference/vaults#local-storage-and-datastore-sync

## Choose a vault type

| Type | Extension | Config | Auth | Use when |
|---|---|---|---|---|
| `local_encryption` | built in | `ssh_key_path`, `auto_generate` (default `true`), `key_file`, `base_dir` | none beyond the swamp-club account | Solo work, per-user credentials, tests |
| `@swamp/aws-sm` | `swamp extension pull @swamp/aws-sm` | `region` (required), `profile` | AWS default credential chain incl. SSO | Team on AWS, shared values |
| `@swamp/azure-kv` | `swamp extension pull @swamp/azure-kv` | `vault_url` (required), `secret_prefix` | `DefaultAzureCredential` (env vars, `az login`, managed identity) | Team on Azure |
| `@swamp/1password` | `swamp extension pull @swamp/1password` | `op_vault` (required), `op_account` | `op` CLI on `PATH`; service account token, desktop app integration, or Connect Server | Team already on 1Password |
| `@collective/name` | `extensions/vaults/*.ts` | your schema | yours | Any other backend; see the [Vault Provider](https://swamp-club.com/manual/reference/extensions/vault-provider) interface |

- Non-local vault types need a collective token with the `vault:*` scope (via `swamp auth login` or `SWAMP_API_KEY`). `local_encryption` needs no scope.
- Use the scoped names. `aws`, `aws-sm`, `azure`, `azure-kv`, `1password` are legacy. `vault create` and `vault migrate --to-type` refuse them. An existing config with a legacy name still loads with a deprecation warning; change `type:` to stop it.
- Custom vault type names must be `@collective/name`. `swamp` and `si` are reserved.
- `swamp vault type search` lists available types.

```bash
swamp vault create local_encryption my-secrets
swamp vault create local_encryption infra --config '{"ssh_key_path":"~/.ssh/id_ed25519"}'   # key must be unencrypted
swamp vault create @swamp/aws-sm my-aws-vault --config '{"region": "us-east-1"}'
swamp vault create @swamp/azure-kv my-azure-vault --config '{"vault_url": "https://my-vault.vault.azure.net"}'
swamp vault create @swamp/1password my-1password-vault --config '{"op_vault": "Private"}'
```

Missing required config fields are named with a re-run command. In a terminal, `vault create` prompts for them; pass `--json` to fail instead.

Provider gotchas:

| Provider | Gotcha |
|---|---|
| AWS SM | Keys map straight to Secrets Manager secret names (path style `myapp/production/db-password` works). Two Swamp vaults on the same account and region are the same store: one can read and overwrite the other's keys. IAM needs `GetSecretValue`, `PutSecretValue`, `CreateSecret`, `ListSecrets`. |
| AWS SM + serve | Do not seed flat `oauth-*` secrets in a shared account. An instance started on an empty datastore without its own OAuth client secret can adopt and delete them. See [use-aws-sm](https://swamp-club.com/manual/how-to/vaults/use-aws-sm#share-an-account-with-swamp-serve). |
| Azure KV | Slashes and underscores in keys become hyphens. Use `secret_prefix` to namespace when several Swamp instances share one Key Vault. |
| 1Password | Key forms: `item-name` (the `password` field), `item-name/field`, or a full `op://vault/item/field` URI. |
| `local_encryption` over `--server` | Key-source fields (`ssh_key_path`, `auto_generate`, `key_file`, `base_dir`) can only be set locally on the host. Remote create/migrate uses the server defaults and refuses other values. |

Sources: https://swamp-club.com/manual/how-to/vaults/use-aws-sm, https://swamp-club.com/manual/how-to/vaults/use-azure-kv, https://swamp-club.com/manual/how-to/vaults/use-1password

## Store, list, inspect, read

```bash
swamp vault put my-secrets api-key                       # hidden prompt
echo "$SECRET" | swamp vault put my-secrets api-key      # scripts and CI
swamp vault put my-secrets api-key --label owner=platform-team --label env=prod
swamp vault list-keys my-secrets                         # names only
swamp vault annotate my-secrets api-key --url https://console.aws.com/iam \
    --notes "Production API key" --label env=prod
swamp vault annotate my-secrets api-key --remove-label env
swamp vault annotate my-secrets api-key --clear
swamp vault inspect my-secrets api-key [--json]          # size, annotation, refresh hook; never the value
swamp vault read-secret my-secrets api-key [--yes]       # prints the value after a confirmation
swamp vault delete my-secrets api-key
swamp vault search [query] --json                        # list vaults
swamp vault get|describe|edit <vault>                    # edit can rename
```

- Value forms: prompt, stdin pipe, third argument, inline `KEY=VALUE`. The last two leak into shell history and process tables. Use them only for test data.
- `--yes` / `-y` overwrites an existing key without confirmation.
- Annotations merge: only the fields you pass change; labels add. The built-in and the three official providers support annotations. A custom provider may not, and then `annotate` errors.
- Every vault command accepts `--server <url>` (env `SWAMP_SERVE_URL`) and `--token <name>.<secret>` to act on a `swamp serve` host.

Source: https://swamp-club.com/manual/reference/vaults#cli-commands

## Reading secrets in definitions and workflows

```yaml
globalArguments:
  api_key: "${{ vault.get('prod-secrets', 'api-key') }}"
methods:
  execute:
    arguments:
      run: "curl -H \"Authorization: Bearer ${{ vault.get('prod-secrets', 'api-key') }}\" https://api.example.com"
      env:
        DB_PASSWORD: "${{ vault.get('prod-secrets', 'db-password') }}"
```

- Quoting styles all work: `'a'`, `\"a\"`, backticks, or unquoted when names are only alphanumerics and hyphens: `vault.get(prod-secrets, api-key)`.
- `vault.put(vault, key, value)` stores a computed value, e.g. `"${{ vault.put('my-secrets', 'generated-key', self.data.attributes.token) }}"`.
- The `vault` context is available in: definition `globalArguments`, `methods.*.arguments`, workflow step task `inputs`, and workflow `forEach.in`.
- Names may come from inputs or env, the value may not: `vault.get(inputs.vaultName, inputs.secretKey)` and `vault.get(prod-secrets, env.KEY_NAME)` are safe.
- A sensitive global argument refuses a literal value at save time. Use a `vault.get()` expression.
- Sensitive method arguments are not auto-vaulted and literals are accepted (and stored in cleartext in the definition). Pass them as `vault.get()` anyway. Swamp scrubs their resolved values from run logs, resource attributes, summary reports and errors.

Source: https://swamp-club.com/manual/reference/vaults#cel-integration

## Secrets and inputs: what leaks

| What is passed | Secret persisted in cleartext? |
|---|---|
| A secret value via `swamp workflow run` `--input`, `--input-file`, `--stdin` | Yes: run record, history index, child runs, evaluated definitions, data of behaviors that record arguments |
| A secret value via `swamp workflow resume` inputs | Yes, once merged |
| A secret value via `${{ env.* }}` | Yes: data of behaviors that record arguments (not redacted) |
| `${{ vault.get(...) }}` via `swamp behavior run --input` | No: resolved at run time and redacted |
| A vault or key name via `env.*` or a workflow input | No |

- A `${{ vault.get(...) }}` passed as a `swamp workflow run` input value is not evaluated. It reaches the step as literal text. Workflow inputs, webhook payloads and stored data are always inert.
- `swamp behavior run` inputs are treated as operator-written and are evaluated. For untrusted text (issue bodies, tickets, scraped pages) add `--literal-inputs`.
- If a secret went through an input, rotate it. `swamp run gc` and `swamp workflow delete` do not remove `.swamp/definitions-evaluated/` or behavior data; use `swamp data delete` for those.

Source: https://swamp-club.com/manual/reference/vaults#secrets-and-inputs

## Shell steps: environment variable mounting

For `command/shell`, Swamp never splices a secret into the command string. Each `vault.get()` (and each sensitive field read via `data.latest()`, `steps.<name>.outputs` or `model.<name>.resource`) becomes `${__SWAMP_VAULT_N}`, and the raw value is passed as an environment variable. Shell metacharacters in the secret are never parsed as syntax.

```yaml
run: "curl -H \"Authorization: Bearer ${{ vault.get('my-secrets', 'api-key') }}\" https://api.example.com"
```

The shell receives:

```
curl -H "Authorization: Bearer ${__SWAMP_VAULT_0}" https://api.example.com
# with env: __SWAMP_VAULT_0=sk-test-12345
```

| Context of a `vault.get()` | Replacement |
|---|---|
| Inside double quotes | `${__SWAMP_VAULT_N}` |
| Outside double quotes | `"${__SWAMP_VAULT_N}"` |
| Inside single quotes | Not expanded by the shell. Step warns: use double quotes |

Sensitive fields are placed by context too, including single quotes and `$'...'` (Swamp closes and reopens the quote). A here-document with a quoted delimiter (`<<'EOF'`) is refused with `secret_destination_refused` before any secret is read. Use `<<EOF`.

Limits:

- A program the command starts with the value as an argument (`sh -c`, `ssh`) sees it in its own command line.
- Sensitive field values shorter than three characters are not redacted.
- A step dispatched to a remote worker gets resolved arguments, so the value is on the worker's command line.
- A `manual_approval` prompt that reads a sensitive field shows the value to the approver.
- Mounting applies to `command/shell` only. Extension code that starts processes passes what it chooses.

Source: https://swamp-club.com/manual/reference/vaults#environment-variable-mounting

## Sensitive fields and where they land

A behavior type marks resource output fields sensitive (`.meta({ sensitive: true })` on a field, or `sensitiveOutput: true` on a spec). After the method runs, Swamp stores each value in a vault and persists a reference:

```yaml
keyMaterial: "${{ vault.get('my-secrets', 'user-aws-ec2-keypair-abc-createKeyPair-KeyMaterial') }}"
```

Auto key format: `{sanitized-type}-{definition-id}-{method}-{field-path}` (`@` removed, `/` and `\` become `-`). Non-string values are JSON-stringified.

Vault resolution order, highest first:

1. Field-level `vaultName` in the type schema (`.meta({ sensitive: true, vaultName: "..." })`).
2. Spec-level `vaultName`: set by the type author, overridden in the definition by `resources.<specName>.vaultName`, overridden per workflow step by `dataOutputOverrides[].vaultName` (step wins over definition).
3. Repo `defaultVault` in `.swamp.yaml`. Also used for `swamp serve` OAuth token storage and device authorization token storage.
4. The first vault ordered by type then id (not creation order, not name; `@`-scoped types sort before `local_encryption`).

No vault at any level is an error. With more than one vault, always set `defaultVault`. `swamp doctor vaults` warns on the step 4 fallback.

Route per definition:

```yaml
type: "@acme/cloud-provisioner"
name: my-provisioner
globalArguments:
  region: us-east-1
resources:
  credentials:
    vaultName: prod-secrets
  config:
    vaultName: dev-secrets
```

Find spec names with `swamp behavior type describe <type>`.

Route per workflow step, optionally per run:

```yaml
name: deploy-prod
vaults: [prod-secrets]
jobs:
  - name: deploy
    steps:
      - name: provision
        task:
          type: model_method
          modelIdOrName: my-provisioner
          methodName: provision
        dataOutputOverrides:
          - specName: credentials
            vaultName: prod-secrets        # or ${{ inputs.vault }}
```

If the workflow has a `vaults:` list, the step's vault must be in it. `swamp workflow validate` reports a fixed name that is not listed; a run refuses an evaluated one before the method starts.

Pre-flight: a mutating method on a behavior with sensitive outputs and no vault configured is rejected before any logic runs (`has sensitive resource output fields but no vault is configured`). Fix: `swamp vault create local_encryption default`, then `defaultVault: default`.

Where a sensitive value read through an expression ends up:

| Where it lands | What is stored or shown |
|---|---|
| `command/shell` command | An environment variable |
| Evaluated definition and workflow caches, run records, binding snapshots, auto-created definitions | The `vault.get()` reference |
| `behavior evaluate` / `workflow evaluate` output, report arguments | `***` |
| Tags, labels, data-name suffixes | `sensitive-<vault>.<key>` (so tag filters on the value do not match) |
| `forEach` step names | `sensitive-<index>` |

`--last-evaluated` refuses an evaluated cache from an older Swamp that may hold plaintext (`evaluated_cache_may_hold_secrets`). Run once without it to rewrite the cache.

Sources: https://swamp-club.com/manual/reference/vaults#sensitive-field-processing, https://swamp-club.com/manual/how-to/vaults/route-sensitive-fields

## Secrets in child processes, serve and workers

A method gets a secret only through: `vault.get()` in its arguments, a sensitive field read back (`readResource`, `data.latest()`, step outputs), `context.vaultService`, or a `runModel` target's own expressions (the caller's secrets are not passed).

| Started by | Secrets it receives | Swamp's `SWAMP_*` variables |
|---|---|---|
| A `command/shell` step | Each secret in `run` as `__SWAMP_VAULT_N` | Removed, except lock variables a nested `swamp` needs |
| `Deno.Command` in extension code | Only what the method passes in `args`/`env` | Inherited, including `SWAMP_API_KEY`, unless `clearEnv: true` |

- Swamp never writes a vault value into the process environment. `env.*` and `Deno.env` see only what existed at process start.
- An `env` option alone merges over the inherited environment. Use `clearEnv: true` and pass `PATH`, `HOME` and the secret explicitly.
- A nested `swamp` command started from a step builds its own vault service, reads that host's `local_encryption` secrets, is not bound by the parent's vault scope, and its output is not redacted by the parent.

Pass a secret to a child process:

```typescript
arguments: z.object({
  apiToken: z.string().meta({ sensitive: true }),
}),
async execute(args, context) {
  const command = new Deno.Command("deploy-cli", {
    args: ["push"],
    clearEnv: true,
    env: {
      PATH: Deno.env.get("PATH") ?? "",
      HOME: Deno.env.get("HOME") ?? "",
      DEPLOY_TOKEN: args.apiToken,
    },
  });
  ...
}
```

```yaml
methods:
  deploy:
    arguments:
      apiToken: ${{ vault.get(prod, DEPLOY_TOKEN) }}
```

Remote workers hold no vault provider and no vault config. The orchestrator resolves secrets and sends values over the encrypted data plane for that dispatch. For a workflow step, serve refuses secrets the step does not need. Separately, serve's own environment (including cloud credentials) goes to workers with every step unless `dispatch-env-allow` limits it.

Source: https://swamp-club.com/manual/reference/vaults#secrets-in-subprocesses-and-serve-runs, https://swamp-club.com/manual/reference/vaults#remote-execution

## Vault scope: grants and `vaults:` lists

| Run | Scope |
|---|---|
| A `swamp serve` run | The `vault:<name>` grants of the principal that triggered it |
| A workflow with a `vaults:` list | The list, on local runs too |
| `swamp behavior run` outside a workflow | None |

A serve run of a workflow with a `vaults:` list is held to both. Either can refuse.

Requirements: serve with `--auth-mode token` or `oauth`, `admin` on `access:*`, every replica on a release that supports vault grants, and no suspended runs from an older release.

Scope a principal (any vault allow means only the named vaults are usable; grant them all in one change):

```yaml
# grants/room-bot.yaml
grants:
  - subject: "user:room-bot"
    effect: allow
    actions: [read]
    resource: "vault:roomcontrol"
  - subject: "user:room-bot"
    effect: allow
    actions: [run, read]
    resource: "workflow:provision-room"
```

```bash
swamp access reload --server wss://swamp.example.com
swamp access check --subject user:room-bot --action read --on vault:erp --server wss://swamp.example.com
```

Block one vault without scoping:

```yaml
grants:
  - subject: "user:ci"
    effect: deny
    actions: [read, write]
    resource: "vault:prod-*"
```

- Write vault denies as `vault:<name>`, not `data:<name>`. A `data:` deny does not apply to runs.
- Sensitive outputs need `read` and `write` on the vault they land in. Give scoped principals a dedicated outputs vault (`defaultVault: bot-outputs`) so you do not hand them author secrets.
- Scheduled runs act as `service:scheduler`, webhook runs as `service:webhook`. A grant on either applies server-wide. To bound one workflow, use its `vaults:` list:

```yaml
name: provision-room
vaults: [roomcontrol, bot-outputs]
```

Run `swamp workflow validate provision-room`: it reports each static `vault.get` name and sensitive-output vault that is not listed.

Source: https://swamp-club.com/manual/how-to/swamp-serve/limit-run-vault-access

## Refresh hooks (short-lived credentials)

A refresh hook is a shell command stored with a secret. On read (`vault.get()` or `read-secret`), if the TTL elapsed, the command runs and its stdout replaces the value. `--refresh-from` and `--refresh-ttl` must be given together.

```bash
swamp vault put my-vault GCP_TOKEN --refresh-from "gcloud auth print-access-token" --refresh-ttl 50m
swamp vault put my-vault AWS_SESSION_TOKEN \
    --refresh-from "aws sso get-role-credentials --role-name MyRole --account-id 123456789012 --region us-east-1 --output text --query 'roleCredentials.sessionToken'" \
    --refresh-ttl 8h
swamp vault put my-vault K8S_TOKEN \
    --refresh-from "kubectl config view --raw -o jsonpath='{.users[0].user.token}'" --refresh-ttl 55m
swamp vault put my-vault GCP_TOKEN --clear-refresh --yes       # keeps the value, drops the hook
swamp vault inspect my-vault GCP_TOKEN                          # shows command, ttl, last refreshed
```

- The command must print only the credential on stdout.
- On non-zero exit, the stale value is returned with a warning and nothing is updated. Do not assume a refresh succeeded.

Sources: https://swamp-club.com/manual/how-to/vaults/auto-refresh-credentials, https://swamp-club.com/manual/reference/vaults#refresh-hooks

## AWS SSO

`@swamp/s3-datastore`, `@swamp/aws-sm` and the `@swamp/aws/*` behaviors use the default AWS SDK chain, which includes SSO profiles. Pass no credentials in `--config`.

```ini
[profile my-sso]
sso_session = my-company
sso_account_id = 123456789012
sso_role_name = PowerUserAccess
region = eu-central-1

[sso-session my-company]
sso_start_url = https://my-company.awsapps.com/start
sso_region = us-east-1
```

```bash
aws sso login --profile my-sso
export AWS_PROFILE=my-sso
aws sts get-caller-identity --profile my-sso
swamp vault create @swamp/aws-sm my-aws-sm --config '{"region": "eu-central-1"}' --json
```

- Set `region` in every profile used with `@swamp/aws/*`. They do not read it from `[sso-session]` and do not follow `source_profile`. No region means `us-east-1`. `AWS_REGION` / `AWS_DEFAULT_REGION` override.
- `AWS_CONFIG_FILE` points to a non-standard config path.
- Expiry shows as `Vault session expired: ... Run 'aws sso login --profile "my-sso"'` (vault) or `Datastore session expired` (datastore), within about 3 s. Behaviors surface `CredentialsProviderError` or `ExpiredTokenException` instead. Re-run `aws sso login` and retry.
- An SSO session does not outlive a long-running `swamp serve`. Use a refresh hook or a non-SSO credential there.
- On plain EC2 with an instance profile, `export AWS_EC2_METADATA_DISABLED=false` so `@swamp/s3-datastore` keeps the metadata lookup on. ECS and EKS need no change.

Source: https://swamp-club.com/manual/how-to/authenticate-to-aws-with-sso

## Audit trail

- Writes (`put`, `delete`, `annotate`) are always recorded when an audit repository exists.
- Reads (`get`) are recorded only when the vault has `auditReads: true`. Set it with `swamp vault create ... --audit-reads` or add it via `swamp vault edit <vault>`.
- Entries go to `.swamp/audit/vault-audit-YYYY-MM-DD.jsonl` with `timestamp`, `action`, `vaultName`, `vaultType`, `secretKey`, `callerContext` (`cli:vault-read-secret`, `expression:vault-resolve`, more may be added).

```bash
swamp vault audit-trail --vault my-secrets --key api-key --action get --since 2026-07-01 --until 2026-07-13 --limit 10
```

Defaults: last 7 days, 100 entries.

Sources: https://swamp-club.com/manual/how-to/vaults/audit-reads, https://swamp-club.com/manual/reference/vaults#vault-audit-trail

## Migrate a vault

`swamp vault migrate` changes a vault's backend in place. The name stays, so every `vault.get('name', ...)` and `defaultVault` keeps working. Use it to move `default` from `local_encryption` to a shared backend when a solo repo becomes a team repo.

```bash
swamp vault migrate my-secrets --to-type @swamp/aws-sm --config '{"region": "us-east-1"}' --dry-run
swamp vault migrate my-secrets --to-type @swamp/aws-sm --config '{"region": "us-east-1"}'
swamp vault list-keys my-secrets
swamp vault read-secret my-secrets api-key --yes
# on a serve host:
swamp vault migrate my-secrets --to-type @swamp/aws-sm --config '{"region": "us-east-1"}' --yes \
    --server wss://swamp.example.com
```

| Condition | Result |
|---|---|
| Same source and target type | Rejected |
| Legacy target type name | Rejected, names the scoped type |
| Copy fails midway | Source unchanged, config not swapped |
| Config delete fails after swap | Orphan config file; vault uses the new backend |
| `--server` | `--to-type` required, `--dry-run` unavailable |

Annotations carry over if both providers support them. Migrating between `local_encryption` vaults needs no `vault:*` scope.

Sources: https://swamp-club.com/manual/how-to/vaults/migrate-vault, https://swamp-club.com/manual/reference/vaults#vault-migration

## Doctor checks

| Command | What it finds |
|---|---|
| `swamp doctor secrets` | Sensitive global arguments holding a cleartext literal instead of `vault.get(...)`, across `models/` and `.swamp/auto-definitions`. Read-only, never prints values. Does not report sensitive method arguments. |
| `swamp doctor vaults` | Behaviors with sensitive outputs and no vault to store them; warns when outputs fall back to the first of several vaults. |

Run both after writing definitions and before handing a repo to a team.

Source: https://swamp-club.com/manual/reference/doctor#doctor-secrets

## Security model as it applies to secrets

- Swamp does not sandbox behaviors, extensions or shell steps. They run with the Swamp process's permissions.
- Redaction prevents accidents. Values from env vars are not redacted, and a step that Base64-encodes a secret before printing gets past redaction.
- Sensitive output fields are only protected if the type author marked them.
- Anyone who can edit a workflow or behavior can run code where it runs. Serve can limit which vaults a run opens, not what a shell command does.
- Approval gates bind only serve-driven runs. A local runner controls the process and can skip a gate.
- With a shared datastore, anyone who can read it can decrypt serve's tokens, because the key is stored there by default. Keep the key in a vault outside the datastore: https://swamp-club.com/manual/how-to/swamp-serve/keep-token-secrets-key-outside-datastore
- Worker machine admins see every secret and environment variable sent to steps placed there.
- Workspaces on one serve host share the OS user and the host environment. They are not a boundary against hostile code. Teams that must not reach each other's secrets need separate accounts or machines.
- Responsibility split: Swamp provides vault support, references and redaction. You provide the vault, its permissions, and rotation.

Source: https://swamp-club.com/manual/explanation/security-model

## Common mistakes

| Mistake | Fix |
|---|---|
| Literal secret in a definition YAML | `${{ vault.get(<vault>, <key>) }}`; run `swamp doctor secrets` |
| Secret value passed as `swamp workflow run --input` | Pass the vault and key names as inputs; resolve with `vault.get(inputs.vaultName, inputs.secretKey)`; rotate the leaked value |
| `${{ vault.get() }}` inside a workflow input value | It stays literal text. Put the expression in the workflow step `inputs`, not the run input |
| Secret through `${{ env.X }}` | Not redacted. Store it in a vault |
| `vault.get()` inside single quotes in a shell `run` | Use double quotes; the shell does not expand `${__SWAMP_VAULT_N}` in single quotes |
| `cat <<'EOF'` around a sensitive field | Use `<<EOF`; quoted delimiters are refused |
| Teammate cannot read `default` secrets after clone or datastore setup | `local_encryption` is per machine. Each person runs `swamp vault put`, or `swamp vault migrate default --to-type @swamp/aws-sm ...` |
| Several vaults, no `defaultVault` | Set `defaultVault` in `.swamp.yaml`; fallback order is by type then UUID |
| `vault create aws-sm ...` | Use `@swamp/aws-sm` (scoped names only) |
| Two Swamp AWS SM vaults on one account and region, expecting isolation | They are the same store. Use different accounts/regions |
| Assuming a refresh hook failure stops the run | It returns the stale value with a warning |
| `Deno.Command` with `env:` only | Add `clearEnv: true`, or `SWAMP_API_KEY` and other `SWAMP_*` leak to the child |
| Scoping a bot with a vault allow but forgetting the outputs vault | Grant `read` and `write` on a dedicated outputs vault |
| Writing vault denies as `data:<name>` | Use `vault:<name>` |
| `vault create local_encryption x --config '{"ssh_key_path":...}' --server ...` | Key-source fields are local-only; run on the serve host |
