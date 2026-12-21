# Official extensions

Snapshot 2026-12-20. Swamp Club publishes 1,049 extensions under the trusted `@swamp` collective, in 34 families. Only the `swamp` collective is trusted by default ([manual](https://swamp-club.com/manual/explanation/extension-trust)). **Check here before you wrap an API or a host tool yourself**: extend an official type (`extending-types.md`) before you clone it. Then search for the exact type with `swamp behavior type search <term>`.

Families with many entries are generated, one extension per cloud service (for example `@swamp/aws/ec2`, `@swamp/gcp/storage`). Pull counts include automatic resolution by other repos and CI, so they measure how often something is fetched, not how good it is.

**Wrap an API or CLI** (`api-wrappers.md`)
- @swamp/aws — 316 extensions, one per service; 281,316 pulls: [registry](https://swamp-club.com/extensions?q=%40swamp/aws)
- @swamp/hetzner-cloud — Hetzner Cloud infrastructure models; 34,502 pulls: [registry](https://swamp-club.com/extensions/@swamp/hetzner-cloud)
- @swamp/gcp — 277 extensions, one per service; 33,613 pulls: [registry](https://swamp-club.com/extensions?q=%40swamp/gcp)
- @swamp/cloudflare — 94 extensions, one per service; 7,987 pulls: [registry](https://swamp-club.com/extensions?q=%40swamp/cloudflare)
- @swamp/git — Git repository operations for swamp workflows; 6,969 pulls: [registry](https://swamp-club.com/extensions/@swamp/git)
- @swamp/kubernetes — Kubernetes operational toolkit — 17 model types covering pods, deployments, statefulsets, services, RBAC, storage, networking, autoscaling, batch…; 3,047 pulls: [registry](https://swamp-club.com/extensions/@swamp/kubernetes)
- @swamp/digitalocean — DigitalOcean infrastructure models; 2,052 pulls: [registry](https://swamp-club.com/extensions/@swamp/digitalocean)
- @swamp/azure — 301 extensions, one per service; 1,477 pulls: [registry](https://swamp-club.com/extensions?q=%40swamp/azure)
- @swamp/vercel — 22 extensions, one per service; 1,429 pulls: [registry](https://swamp-club.com/extensions?q=%40swamp/vercel)
- @swamp/tailscale — Tailscale tailnet management models; 387 pulls: [registry](https://swamp-club.com/extensions/@swamp/tailscale)
- @swamp/voxtype — 2 extensions: speech to text kept as swamp data, and a sample app; 16 pulls: [registry](https://swamp-club.com/extensions?q=%40swamp/voxtype)

**Hosts and devices** (`hosts-and-devices.md`)
- @swamp/cfgmgmt — SSH-based configuration management for Linux, with package and command models for macOS; 29,117 pulls: [registry](https://swamp-club.com/extensions/@swamp/cfgmgmt)
- @swamp/ssh — Run commands, copy files, and open port forwards across a declared set of hosts over SSH; 15,605 pulls: [registry](https://swamp-club.com/extensions/@swamp/ssh)
- @swamp/container-image — Build, run, and push container images via Docker, Podman, or Apple Containers; 1,791 pulls: [registry](https://swamp-club.com/extensions/@swamp/container-image)
- @swamp/deno-runner — Install and run Deno commands; 843 pulls: [registry](https://swamp-club.com/extensions/@swamp/deno-runner)

**Vault and datastore providers** (`vault-and-datastore-providers.md`)
- @swamp/s3-datastore — Store data in an Amazon S3 bucket with local cache synchronization; 1,141,329 pulls: [registry](https://swamp-club.com/extensions/@swamp/s3-datastore)
- @swamp/gcs-datastore — Store data in a Google Cloud Storage bucket with local cache synchronization; 733,549 pulls: [registry](https://swamp-club.com/extensions/@swamp/gcs-datastore)
- @swamp/1password — Read, write, delete, and annotate secrets stored in 1Password using the `op` CLI; 251,820 pulls: [registry](https://swamp-club.com/extensions/@swamp/1password)
- @swamp/aws-sm — Read, write, and delete secrets stored in AWS Secrets Manager, with support for vault annotations (`swamp vault annotate` / `swamp vault inspect`); 25,618 pulls: [registry](https://swamp-club.com/extensions/@swamp/aws-sm)
- @swamp/s3-datastore-bootstrap — One-shot bootstrap for @swamp/s3-datastore; 22,179 pulls: [registry](https://swamp-club.com/extensions/@swamp/s3-datastore-bootstrap)
- @swamp/azure-kv — Read, write, and delete secrets stored in Azure Key Vault; 4,122 pulls: [registry](https://swamp-club.com/extensions/@swamp/azure-kv)
- @swamp/gcs-datastore-bootstrap — One-shot bootstrap for @swamp/gcs-datastore; 2,855 pulls: [registry](https://swamp-club.com/extensions/@swamp/gcs-datastore-bootstrap)
- @swamp/gcp-sm — Read, write, and delete secrets stored in Google Cloud Secret Manager, with support for vault annotations (`swamp vault annotate` / `swamp vault…; 445 pulls: [registry](https://swamp-club.com/extensions/@swamp/gcp-sm)

**Lifecycles and state machines** (`lifecycles-and-state-machines.md`)
- @swamp/software-factory — A fully generic, model-driven state machine for guiding agents through a software development lifecycle; 214,915 pulls: [registry](https://swamp-club.com/extensions/@swamp/software-factory)
- @swamp/stagecraft — stagecraft builds factories; 87,731 pulls: [registry](https://swamp-club.com/extensions/@swamp/stagecraft)
- @swamp/issue-lifecycle — Interactive triage and implementation planning for swamp-club lab issues; 1,713 pulls: [registry](https://swamp-club.com/extensions/@swamp/issue-lifecycle)

**Agents in workflows** (`agents-in-workflows.md`)
- @swamp/typesafe-ai — Ask TypeSafe's System One models (Jev) typed questions from swamp and branch workflows on the calibrated answers; 39,462 pulls: [registry](https://swamp-club.com/extensions/@swamp/typesafe-ai)
- @swamp/agent-runner — Run AI coding agents (Claude, Codex) with structured output for CI integration; 14,613 pulls: [registry](https://swamp-club.com/extensions/@swamp/agent-runner)
- @swamp/agent-sessions — Import what coding agents did in this repo as agent session records, the data the dashboard's Agent sessions page reads; 202 pulls: [registry](https://swamp-club.com/extensions/@swamp/agent-sessions)

**Audits and reports** (`audits-and-reports.md`)
- @swamp/cve — 9 extensions: one per published CVE or supply-chain incident (each finds exposure; most also mitigate), plus a daily CVE research pipeline; 4,961 pulls: [registry](https://swamp-club.com/extensions?q=%40swamp/cve)
- @swamp/instance-sbom — A CycloneDX 1.6 SBOM of every serve instance in a federation, and an app on the hub to read them; 2 pulls: [registry](https://swamp-club.com/extensions/@swamp/instance-sbom)

**Apps** (`apps.md`)
- @swamp/serve-hub — A read-only dashboard app for a serve federation hub; 855 pulls: [registry](https://swamp-club.com/extensions/@swamp/serve-hub)
- @swamp/piper — 2 extensions: Piper text to speech and a sample app; 11 pulls: [registry](https://swamp-club.com/extensions?q=%40swamp/piper)

**Swamp tooling** (`swamp-tooling.md`)
- @swamp/extension-probe — Pull a swamp extension into a sandbox, describe its behavior types, and run every method blind, recording what each method did and which methods…; 7 pulls: [registry](https://swamp-club.com/extensions/@swamp/extension-probe)
