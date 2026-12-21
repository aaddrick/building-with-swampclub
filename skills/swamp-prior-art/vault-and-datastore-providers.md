# Shape: Vault and datastore providers

Snapshot 2026-12-20. Pull counts and scores are from the registry on that date.

**Use when** Swamp itself must store its secrets or its `.swamp` data somewhere the built-ins do not cover: a password manager your team already uses (1Password Connect, KeePassXC, Passbolt, HashiCorp Vault), a local encrypted file (SOPS+age, systemd-creds, macOS Keychain), a credential minted on each read, or a shared datastore on DynamoDB, Postgres, Azure Blob, MongoDB, Valkey or RethinkDB.

Check the built-ins and official providers first (`projects/official.md`). Vaults: built-in `local_encryption`; official `@swamp/aws-sm`, `@swamp/azure-kv`, `@swamp/gcp-sm`, `@swamp/1password`; refresh hooks (`swamp vault put --refresh-from ... --refresh-ttl ...`) already cover many short-lived tokens. Datastores: built-in filesystem; official `@swamp/s3-datastore`, `@swamp/gcs-datastore`. See `../building-with-swampclub/reference/vaults.md` and `../building-with-swampclub/reference/repo-and-agents.md`.

## The shape

```
vault provider       export const vault = { type, name, description, configSchema, createProvider(name, config) }
                     provider: get(key) → value or throw · put(key, value) · list() → names only · getName()
   store             KV / password manager / keychain / encrypted file
   mint              derive a fresh credential on every get(); put() refused; list() returns the one key
   wire              swamp vault create <type> <name> --config '{...}'  → definitions use ${{ vault.get(name, KEY) }}

datastore provider   export const datastore = { type, name, description, configSchema, createProvider(config) }
                     required: createLock · createVerifier · resolveDatastorePath; optional sync service, v3 hosting
   lock              conditional write / CAS / lease → nonce fencing token + TTL + heartbeat;
                     acquire reclaims stale locks; forceRelease(nonce) is the break-glass path
   blobs             chunk anything above the backend's item limit
   bootstrap         one-shot behavior: create the backing store least-privilege → switch the repo's datastore
   observe           OpenTelemetry spans on get/put/lock/sync; announce and cap load tests
```

For a gcloud token, the manual's refresh hook is enough: `swamp vault put my-vault GCP_TOKEN --refresh-from "gcloud auth print-access-token" --refresh-ttl 50m` (https://swamp-club.com/manual/reference/vaults). Write a mint-on-read provider only when no value may ever be stored, or the TTL cannot be predicted.

The vault sketch is trimmed from a real read-only provider, [@atalanta/gcloud-token](https://github.com/Atalanta/swamp-gcloud-token), with the contract from https://swamp-club.com/manual/reference/extensions/vault-provider. Subprocess helpers are elided.

```ts
// extensions/vaults/gcloud_token.ts   (trimmed from Atalanta/swamp-gcloud-token)
import { z } from "npm:zod@4.4.3";

const TOKEN_KEY = "ACCESS_TOKEN";
const configSchema = z.object({
  gcloudPath: z.string().describe("Absolute path to the gcloud binary"),
  scopes: z.string().describe("Comma-separated OAuth scopes to request"),
  timeoutMs: z.number().int().positive().default(30_000).describe("Ceiling for one gcloud call"),
}).strict();                                   // a config typo fails loudly instead of being dropped

class GcloudTokenProvider {
  constructor(private name: string, private config: z.output<typeof configSchema>) {}
  getName(): string { return this.name; }
  async get(secretKey: string): Promise<string> {
    if (secretKey !== TOKEN_KEY) throw new Error(`Vault '${this.name}' only serves '${TOKEN_KEY}'`);
    const { code, stdout, stderr } = await runGcloud(this.config);   // elided: spawn with timeout
    if (code !== 0) throw new Error(`gcloud auth print-access-token failed (exit ${code}): ${stderr}`);
    if (!stdout.trim()) throw new Error("gcloud returned an empty token");
    return stdout.trim();                       // minted per read, never stored
  }
  put(_k: string, _v: string): Promise<void> {
    return Promise.reject(new Error(`Vault '${this.name}' is read-only; it mints tokens`));
  }
  list(): Promise<string[]> { return Promise.resolve([TOKEN_KEY]); }   // names only, never values
}

export const vault = {
  type: "@atalanta/gcloud-token",
  name: "gcloud Access Token",
  description: "Mints a fresh Google OAuth access token on each read via the gcloud CLI.",
  configSchema,
  createProvider(name: string, config: Record<string, unknown>) {
    return new GcloudTokenProvider(name, configSchema.parse(config));
  },
};
```

```bash
# manifest: vaults: [gcloud_token.ts]   (datastores: [<file>.ts] for a datastore provider)
swamp vault create @yourcollective/kv-vault team --config '{"endpoint": "https://kv.example.com"}'
swamp datastore setup extension @yourcollective/my-datastore --config '{"bucket": "my-bucket"}'
```

## Variants

- **Password manager or secret server over HTTP**: 1Password Connect over HTTP with a bearer token, without the `op` binary the official `@swamp/1password` needs (the official one also runs headless through `OP_SERVICE_ACCOUNT_TOKEN` or Connect Server; https://swamp-club.com/manual/how-to/vaults/use-1password) ([@sntxrr/1password-connect](https://swamp-club.com/extensions/@sntxrr/1password-connect)); HashiCorp Vault KV v1/v2 ([@webframp/hashicorp-vault](https://swamp-club.com/extensions/@webframp/hashicorp-vault), [@jamesakeech/hashicorp-vault](https://swamp-club.com/extensions/@jamesakeech/hashicorp-vault)); Scaleway Secret Manager and AWS SSM Parameter Store ([@sntxrr/scaleway-secret-manager-vault](https://swamp-club.com/extensions/@sntxrr/scaleway-secret-manager-vault), [@zts/aws-ssm](https://swamp-club.com/extensions/@zts/aws-ssm)).
- **Local CLI or desktop app**: `pass` and `gopass` from @webframp; the macOS Keychain through the `security` CLI ([@bixu/macos-keychain](https://swamp-club.com/extensions/@bixu/macos-keychain), [@webframp/macos-keychain](https://swamp-club.com/extensions/@webframp/macos-keychain)); Passbolt CLI ([@phy2vir/passbolt](https://swamp-club.com/extensions/@phy2vir/passbolt)); a running KeePassXC through the keepassxc-proxy browser protocol ([@magistr/keepassxc](https://swamp-club.com/extensions/@magistr/keepassxc)).
- **Encrypted files, no network**: SOPS+age, fully local ([@zocc/sops-age](https://swamp-club.com/extensions/@zocc/sops-age)); one encrypted file per secret, where a write needs only the recipients' public keys ([@dataverket/sops](https://swamp-club.com/extensions/@dataverket/sops)); `systemd-creds --user`, encrypted at rest and bound to UID and machine ([@svendowideit/systemd-creds](https://swamp-club.com/extensions/@svendowideit/systemd-creds)).
- **Mint on read, read-only**: a fresh OAuth token from `gcloud` on every `get()` ([@atalanta/gcloud-token](https://swamp-club.com/extensions/@atalanta/gcloud-token)). Compare with built-in refresh hooks, which cache the value for a TTL.
- **Credential helpers beside a vault**: a native-JS Kerberos/SPNEGO token producer other behaviors call ([@kneel/krb5](https://swamp-club.com/extensions/@kneel/krb5)); a TPM-backed GPG key that presents `GNUPGHOME` to a pass vault ([@shrug/tpm/gpg-key](https://swamp-club.com/extensions/@shrug/tpm/gpg-key)); self-signed certs whose key goes straight into a vault ([@evrardjp/selfcert](https://swamp-club.com/extensions/@evrardjp/selfcert)).
- **Datastore with conditional-write locks**: DynamoDB with fencing tokens, TTL as defense in depth and blobs chunked above 400 KB ([@webframp/dynamodb-datastore](https://swamp-club.com/extensions/@webframp/dynamodb-datastore)); Postgres row locks with fencing across failover ([@webframp/postgres-datastore](https://swamp-club.com/extensions/@webframp/postgres-datastore)); Azure Blob lease id as fencing nonce with ETag-conditional writes ([@webframp/azure-blob-datastore](https://swamp-club.com/extensions/@webframp/azure-blob-datastore)); Valkey `SET NX` locks with a sorted-set path index ([@webframp/valkey-datastore](https://swamp-club.com/extensions/@webframp/valkey-datastore)); RethinkDB atomic CAS with stale-lock takeover ([@shrug/rethinkdb-datastore](https://swamp-club.com/extensions/@shrug/rethinkdb-datastore)).
- **v3 hosting with a control plane**: MongoDB hosting the v3 commit-log format with a fenced writer lease and chunks above 15 MB for the BSON limit ([@keeb/mongodb-datastore](https://swamp-club.com/extensions/@keeb/mongodb-datastore)); MongoDB with an orphan-sweep maintenance workflow ([@magistr/mongodb-datastore](https://swamp-club.com/extensions/@magistr/mongodb-datastore)).
- **Reuse an existing lock protocol**: GitLab's Terraform state HTTP API locking as the datastore lock ([@webframp/gitlab-datastore](https://swamp-club.com/extensions/@webframp/gitlab-datastore)).
- **Datastore plus query type**: DuckDB and Turso as both a datastore backend and a query behavior ([@zocc/duckdb](https://swamp-club.com/extensions/@zocc/duckdb), [@zocc/turso](https://swamp-club.com/extensions/@zocc/turso)).
- **Bootstrap behavior per backend**: create the backing store with least privilege, then switch the repo's datastore. Aurora, DynamoDB (table plus least-privilege IAM policy), Azure Blob, GitLab (scoped token) and ElastiCache from @webframp ([@webframp/dynamodb-datastore-bootstrap](https://swamp-club.com/extensions/@webframp/dynamodb-datastore-bootstrap)).
- **Maintenance**: stats and garbage collection for datastore namespaces with guarded drops of retired ones ([@keeb/mongodb-stats](https://swamp-club.com/extensions/@keeb/mongodb-stats)).

## Field lessons

- Locks need a nonce fencing token, a TTL and a heartbeat. This is the manual's lock contract: stale locks are reclaimed by the next writer in `acquire`, and `forceRelease(expectedNonce)` is the break-glass path. https://swamp-club.com/manual/reference/datastore-configuration ; https://swamp-club.com/manual/reference/extensions/datastore-provider. Implemented by @webframp (DynamoDB, Postgres, Azure Blob), @keeb and @magistr (MongoDB), @shrug (RethinkDB); @webframp/valkey-datastore uses `SET NX` and @webframp/gitlab-datastore reuses GitLab's lock.
- Chunk blobs above the backend's item limit: 400 KB in DynamoDB, the 16 MB BSON limit in MongoDB (@keeb chunks above 15 MB). For v3, Swamp cuts chunks at `min(16 MiB, maxChunkBytes)` and a bridged host declares at least 4 MiB, so a backend with a smaller item limit must chunk inside `storage()`. https://swamp-club.com/manual/reference/extensions/datastore-provider
- `datastore setup --format 3` needs `datastoreWideLease`, `datastoreControlPlaneStore`, `storage` and `listNamespaces`. Pass `assertLockConformance`, `assertVerifierConformance` and `assertSyncServiceConformance`, then `assertV3HostingConformance`. https://swamp-club.com/manual/how-to/extensions/host-a-v3-datastore
- A monolithic ~95 MB index in a shared S3 datastore plus a global write lock, over a residential uplink, wedged four processes, one for nearly ten hours. @mgreten (reported). https://matgreten.dev/posts/swamp-fables/
- Each DynamoDB fix moved the ceiling: four rounds covering a hot GSI partition, then lock contention, then catalog metadata. @webframp (reported). https://webframp.com/posts/seven-months-with-swamp/
- A separate load test of 500 Fargate workers compared S3 against @webframp's Postgres datastore for lock contention and pushed about 3x Swamp's lifetime telemetry in a couple of hours (reported). https://webframp.com/posts/six-million-events/
- Swamp core telemetry records your test traffic: that 500-worker test briefly overwhelmed Swamp Club ingest, from ~12.5M to 32M events in a day (reported). The Swamp team welcomed the test; @webframp still advises announcing and capping the next one and watching the telemetry rate. Tell the team first. @webframp and @keeb: https://webframp.com/posts/six-million-events/ ; https://keeb.dev/2026/07/22/three-minutes-of-trouble/
- Emit OpenTelemetry spans for backend calls inside vault and datastore providers. Core already emits `swamp.vault.get`, `swamp.datastore.sync` and `swamp.lock.acquire` spans (https://swamp-club.com/manual/reference/opentelemetry); provider spans add the backend-call detail. @webframp's gopass, HashiCorp Vault, Keychain, DynamoDB, Azure Blob and Postgres providers; @jamesakeech/hashicorp-vault.
- Ship a one-shot bootstrap behavior next to each datastore backend; it provisions least privilege and then switches the repo. Official precedents: [@swamp/s3-datastore-bootstrap](https://swamp-club.com/extensions/@swamp/s3-datastore-bootstrap), [@swamp/gcs-datastore-bootstrap](https://swamp-club.com/extensions/@swamp/gcs-datastore-bootstrap); @webframp ships one per backend.
- Keep `datastoreControlPlaneStore()` construction request-free; it runs before every command. Run the conformance tests from `@swamp-club/swamp-testing`, imported from test files only or the packager bundles them. https://swamp-club.com/manual/reference/extensions/datastore-provider ; https://swamp-club.com/manual/how-to/extensions/host-a-v3-datastore. See `../building-with-swampclub/reference/extensions.md`.
- `list()` returns key names only and `get()` throws on a missing key. https://swamp-club.com/manual/reference/extensions/vault-provider. Mark secret vault and datastore config fields `.meta({ sensitive: true })`; the scorecard reads them. https://swamp-club.com/manual/reference/extensions/scorecard-rubric
- When the credential is a collective token, creating a custom-provider vault needs the `vault:*` scope and a custom datastore needs `datastore:*`. The scope rule applies only to collective tokens. https://swamp-club.com/manual/reference/extensions/vault-provider ; https://swamp-club.com/manual/reference/extensions/datastore-provider
- Keep secrets out of argv and shell history: `swamp vault put` prompts, and a token reaches a container from a vault, never argv. @vcjdeboer: https://vcjdeboer.github.io/keep-the-tape-rolling/ ; @sntxrr: https://www.youtube.com/watch?v=iwRLGNUK5Vo
- `local_encryption` is per machine on purpose: shared workflows, per-user credentials. Move to a shared provider only when the team needs the same value; the vault name survives `swamp vault migrate`. https://swamp-club.com/manual/reference/vaults#local-storage-and-datastore-sync
- Going from solo to team, move the datastore first, then decide vaults, then commit. https://swamp-club.com/manual/how-to/collaborate. See `../building-with-swampclub/reference/repo-and-agents.md`.
- Keep the serve audit store and token-secrets key outside a shared datastore; anyone who can read it could decrypt server tokens. https://swamp-club.com/manual/how-to/swamp-serve/keep-token-secrets-key-outside-datastore. See `../building-with-swampclub/reference/serve-and-remote.md`.

## Flagships

**@webframp/dynamodb-datastore** (33,546 pulls; a count this high likely includes automated pulls). Stores Swamp runtime data in DynamoDB with conditional-write distributed locking (fencing tokens, TTL as defense in depth), blobs chunked above the 400 KB item limit, and OpenTelemetry spans for DynamoDB calls, lock acquisition and release, and push/pull sync. The author wrote up four rounds of ceiling fixes. Its sibling [@webframp/dynamodb-datastore-bootstrap](https://swamp-club.com/extensions/@webframp/dynamodb-datastore-bootstrap) creates the table and a least-privilege IAM policy. [registry](https://swamp-club.com/extensions/@webframp/dynamodb-datastore) · [source](https://github.com/webframp/swamp-extensions) · [write-up](https://webframp.com/posts/seven-months-with-swamp/)

**@sntxrr/1password-connect** (1,386 pulls). A vault backend for 1Password Connect: read and write secrets over Connect's HTTP API with a bearer token, without the `op` binary that the official `@swamp/1password` provider shells out to. The official provider also runs headless through `OP_SERVICE_ACCOUNT_TOKEN` or Connect Server (https://swamp-club.com/manual/how-to/vaults/use-1password); pick this one when you cannot install `op`. Read it for an HTTP-only variant of a vault you already have. [registry](https://swamp-club.com/extensions/@sntxrr/1password-connect) · [source](https://github.com/sntxrr/swamp-1password-connect)

**@atalanta/gcloud-token** (38 pulls). A read-only vault that runs `gcloud auth print-access-token` on every read and returns the token without storing it; `put()` is refused, `list()` returns the one key, a strict config schema turns typos into errors, and a timeout stops a wedged gcloud from blocking the caller. It handles corporate TLS-inspecting proxies through configured Python and CA bundle paths. Read it as the smallest complete provider with tests and docs. [registry](https://swamp-club.com/extensions/@atalanta/gcloud-token) · [source](https://github.com/Atalanta/swamp-gcloud-token)

Full list: `projects/vault-and-datastore-providers.md`.

Related shapes: `api-wrappers.md` (secrets minted by wrappers and delivered into vaults), `hosts-and-devices.md` (keys for SSH and device transports), `extending-types.md` (extending a type instead of Swamp itself). Vault and datastore reference: `../building-with-swampclub/reference/vaults.md`, `../building-with-swampclub/reference/repo-and-agents.md`.
