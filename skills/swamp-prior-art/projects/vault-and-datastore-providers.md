# Projects: Vault and datastore providers

Snapshot 2026-12-20. Pull counts are from the registry on that date.

Community projects that use this shape, grouped by sub-type. Within a group, entries are sorted by pulls. Very high pull counts likely include automated or dependency pulls. Numbers in descriptions are author-reported. The shape, sketch, variants and field lessons are in `vault-and-datastore-providers.md`.

**Vault providers: secret managers and password stores**
- @sntxrr/1password-connect — 1Password Connect vault over HTTP with bearer token for headless use; 1,386 pulls: [registry](https://swamp-club.com/extensions/@sntxrr/1password-connect) · [source](https://github.com/sntxrr/swamp-1password-connect)
- @zocc/sops-age — SOPS+age vault, fully local; 628 pulls: [registry](https://swamp-club.com/extensions/@zocc/sops-age) · [source](https://github.com/CCAgentOrg/swamp-zocc-extensions/tree/main/vault/sops-age)
- @webframp/hashicorp-vault — HashiCorp Vault KV with OTel spans; 218 pulls: [registry](https://swamp-club.com/extensions/@webframp/hashicorp-vault) · [source](https://github.com/webframp/swamp-extensions)
- @webframp/gopass — gopass vault with OpenTelemetry spans for get/put/list; 150 pulls: [registry](https://swamp-club.com/extensions/@webframp/gopass) · [source](https://github.com/webframp/swamp-extensions)
- @jamesakeech/hashicorp-vault — HashiCorp Vault KV v1/v2 vault provider that emits OpenTelemetry spans per request; 118 pulls: [registry](https://swamp-club.com/extensions/@jamesakeech/hashicorp-vault) · [source](https://github.com/jimmykeech/swamp-extensions)
- @webframp/macos-keychain — macOS Keychain vault with OTel spans; 117 pulls: [registry](https://swamp-club.com/extensions/@webframp/macos-keychain) · [source](https://github.com/webframp/swamp-extensions)
- @webframp/pass — pass CLI vault; 99 pulls: [registry](https://swamp-club.com/extensions/@webframp/pass) · [source](https://github.com/webframp/swamp-extensions)
- @svendowideit/systemd-creds — Vault backend on systemd-creds --user; 76 pulls: [registry](https://swamp-club.com/extensions/@svendowideit/systemd-creds) · [source](https://github.com/svendowideit/swamp-extensions)
- @dataverket/sops — SOPS+age vault, one encrypted file per secret; writes need only recipients' public keys; 74 pulls: [registry](https://swamp-club.com/extensions/@dataverket/sops) · [source](https://github.com/dataverket-org/swamp-extensions)
- @phy2vir/passbolt — Passbolt CLI vault provider; 41 pulls: [registry](https://swamp-club.com/extensions/@phy2vir/passbolt) · [source](https://github.com/phy2vir/swamp-passbolt)
- @bixu/macos-keychain — Vault backed by macOS Keychain via the security CLI, with key listing; 34 pulls: [registry](https://swamp-club.com/extensions/@bixu/macos-keychain) · [source](https://github.com/bixu/swamp-extensions)
- @sntxrr/scaleway-secret-manager-vault — Vault backend on Scaleway Secret Manager; 31 pulls: [registry](https://swamp-club.com/extensions/@sntxrr/scaleway-secret-manager-vault) · [source](https://github.com/sntxrr/swamp-scaleway)
- @magistr/keepassxc — Vault provider backed by running KeePassXC via keepassxc-proxy browser protocol; 26 pulls: [registry](https://swamp-club.com/extensions/@magistr/keepassxc) · [source](https://github.com/umag/swamp-workspace)
- @zts/aws-ssm — AWS SSM Parameter Store vault; 23 pulls: [registry](https://swamp-club.com/extensions/@zts/aws-ssm) · [source](https://github.com/zts/swamp-extensions)

**Vault providers that mint or derive credentials**
- @evrardjp/selfcert — Generates self-signed certs with node:crypto and stores cert and key in a vault; 44 pulls: [registry](https://swamp-club.com/extensions/@evrardjp/selfcert) · [source](https://github.com/evrardjp/swamp-extensions/tree/main/selfcert)
- @kneel/krb5 — Native JS Kerberos/SPNEGO token producer used by other behaviors; 40 pulls: [registry](https://swamp-club.com/extensions/@kneel/krb5) · [source](https://github.com/NeilHanlon/swamp-krb5)
- @atalanta/gcloud-token — Read-only vault that shells to gcloud on every read to mint a fresh OAuth token; 38 pulls: [registry](https://swamp-club.com/extensions/@atalanta/gcloud-token) · [source](https://github.com/Atalanta/swamp-gcloud-token)
- @shrug/tpm/gpg-key — TPM-backed GPG key presenting GNUPGHOME for a pass vault; 29 pulls: [registry](https://swamp-club.com/extensions/@shrug/tpm/gpg-key) · [source](https://github.com/shrugpw/swamp-extensions)

**Datastore providers**
- @webframp/dynamodb-datastore — DynamoDB datastore: conditional-write locks, fencing tokens, chunked blobs over 400 KB, OTel spans; 33,546 pulls: [registry](https://swamp-club.com/extensions/@webframp/dynamodb-datastore) · [source](https://github.com/webframp/swamp-extensions)
- @webframp/azure-blob-datastore — Azure Blob datastore: lease locking, ETag-conditional writes, OTel spans, creds via vault.get; 555 pulls: [registry](https://swamp-club.com/extensions/@webframp/azure-blob-datastore) · [source](https://github.com/webframp/swamp-extensions)
- @keeb/mongodb-datastore — MongoDB datastore hosting swamp's v3 commit-log format with control plane and fenced writer lease; 377 pulls: [registry](https://swamp-club.com/extensions/@keeb/mongodb-datastore) · [source](https://github.com/keeb/swamp-mongodb-datastore)
- @webframp/postgres-datastore — Postgres datastore with row locks, fencing tokens, OTel spans, connection string from vault; 308 pulls: [registry](https://swamp-club.com/extensions/@webframp/postgres-datastore) · [source](https://github.com/webframp/swamp-extensions)
- @webframp/valkey-datastore — Valkey/Redis datastore with sorted-set path index and SET NX locks; 247 pulls: [registry](https://swamp-club.com/extensions/@webframp/valkey-datastore) · [source](https://github.com/webframp/swamp-extensions)
- @webframp/gitlab-datastore — GitLab datastore via Terraform state HTTP API locking; 109 pulls: [registry](https://swamp-club.com/extensions/@webframp/gitlab-datastore) · [source](https://github.com/webframp/swamp-extensions)
- @jamesakeech/mongodb-datastore — MongoDB datastore for shared repos with distributed locks and content-addressed storage; fork of another author's; 73 pulls: [registry](https://swamp-club.com/extensions/@jamesakeech/mongodb-datastore) · [source](https://github.com/jimmykeech/swamp-extensions)
- @magistr/mongodb-datastore — MongoDB datastore: TTL/heartbeat/nonce-fenced locks, content-addressed blob sync, chunking under 16 MB BSON, orphan-sweep workflow; 65 pulls: [registry](https://swamp-club.com/extensions/@magistr/mongodb-datastore) · [source](https://github.com/umag/swamp-mongodb-datastore)
- @zocc/duckdb — DuckDB query type and datastore backend; 50 pulls: [registry](https://swamp-club.com/extensions/@zocc/duckdb) · [source](https://github.com/CCAgentOrg/swamp-zocc-extensions/tree/main/datastore/duckdb)
- @shrug/rethinkdb-datastore — RethinkDB datastore with atomic CAS lock, heartbeat, stale-lock takeover; 35 pulls: [registry](https://swamp-club.com/extensions/@shrug/rethinkdb-datastore) · [source](https://github.com/shrugpw/swamp-rethinkdb-datastore)
- @zocc/turso — Turso datastore and query type; 35 pulls: [registry](https://swamp-club.com/extensions/@zocc/turso) · [source](https://github.com/CCAgentOrg/swamp-zocc-extensions/tree/main/datastore/turso)
- @dodgy-cloud/oci-object-storage-datastore — Datastore storing swamp runtime data in an OCI Object Storage bucket with local cache sync; 8 pulls: [registry](https://swamp-club.com/extensions/@dodgy-cloud/oci-object-storage-datastore) · [source](https://github.com/tgmux/swamp-oci-object-storage-datastore)

**Datastore bootstraps and maintenance**
- @webframp/aurora-datastore-bootstrap — Creates Aurora cluster and switches repo to Postgres datastore; 57 pulls: [registry](https://swamp-club.com/extensions/@webframp/aurora-datastore-bootstrap) · [source](https://github.com/webframp/swamp-extensions)
- @webframp/gitlab-datastore-bootstrap — Validates GitLab access, creates scoped token, switches datastore; 57 pulls: [registry](https://swamp-club.com/extensions/@webframp/gitlab-datastore-bootstrap) · [source](https://github.com/webframp/swamp-extensions)
- @webframp/dynamodb-datastore-bootstrap — Creates DynamoDB table and least-privilege IAM policy for the datastore; 52 pulls: [registry](https://swamp-club.com/extensions/@webframp/dynamodb-datastore-bootstrap) · [source](https://github.com/webframp/swamp-extensions)
- @webframp/azure-blob-datastore-bootstrap — Creates storage account and switches repo to Blob datastore; 50 pulls: [registry](https://swamp-club.com/extensions/@webframp/azure-blob-datastore-bootstrap) · [source](https://github.com/webframp/swamp-extensions)
- @keeb/mongodb-stats — Stats and GC for MongoDB datastore namespaces with guarded drops; 45 pulls: [registry](https://swamp-club.com/extensions/@keeb/mongodb-stats) · [source](https://github.com/keeb/mongo-stats)
- @webframp/elasticache-datastore-bootstrap — Creates ElastiCache Valkey for the datastore; 45 pulls: [registry](https://swamp-club.com/extensions/@webframp/elasticache-datastore-bootstrap) · [source](https://github.com/webframp/swamp-extensions)

**Also seen as a secondary shape**
- [@sntxrr/home-ip](https://swamp-club.com/extensions/@sntxrr/home-ip), [@webframp/bench-datastore](https://swamp-club.com/extensions/@webframp/bench-datastore), [@sntxrr/aws-access-key](https://swamp-club.com/extensions/@sntxrr/aws-access-key), [@sntxrr/b2-key](https://swamp-club.com/extensions/@sntxrr/b2-key), [@evrardjp/ssh-ca](https://swamp-club.com/extensions/@evrardjp/ssh-ca), [@svendowideit/postgres](https://swamp-club.com/extensions/@svendowideit/postgres)
