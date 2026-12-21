# Projects: Tooling for Swamp Itself

Snapshot 2026-12-20. Pull counts are from the registry on that date.

Community projects that use this shape, grouped by sub-type and sorted by pulls within a group. One line per extension, from its registry description. Numbers in a line are author-reported. The two @keeb rows are listed by the registry as skills-only, and their pull counts likely reflect dependency and other automated fetches; see `swamp-tooling.md` for why that label can mislead. The shape, sketch, variants and field lessons are in `swamp-tooling.md`.

**Agent skills, skills-only packages and agent docs**
- @keeb/ssh — Listed as skills-only, but ships an uncatalogued SSH exec, upload, sync and wait behavior that other @keeb extensions depend on; 96,305 pulls: [registry](https://swamp-club.com/extensions/@keeb/ssh) · [source](https://github.com/keeb/swamp-ssh)
- @keeb/grafana — Listed as skills-only after its behavior went uncatalogued; Grafana dashboards and alerts via API; 95,265 pulls: [registry](https://swamp-club.com/extensions/@keeb/grafana) · [source](https://github.com/keeb/swamp-grafana)
- @vcjdeboer/session-suite — Skill-only extension guiding the session suite; 47 pulls: [registry](https://swamp-club.com/extensions/@vcjdeboer/session-suite) · [source](https://github.com/vcjdeboer/session-suite)
- @magistr/claude-sessions — Reads Claude Code JSONL session transcripts into swamp data for later query; 39 pulls: [registry](https://swamp-club.com/extensions/@magistr/claude-sessions) · [source](https://github.com/umag/swamp-workspace)
- @henryrennerv/swamp-logger — Skill pointing swamp telemetryEndpoint at a local logger to capture CLI telemetry; 37 pulls: [registry](https://swamp-club.com/extensions/@henryrennerv/swamp-logger) · [source](https://github.com/henry-renner-v/swamp-extensions)
- @alvagante/loopq — Skill package for operating local loopq coding-agent queues; 30 pulls: [registry](https://swamp-club.com/extensions/@alvagante/loopq) · [source](https://github.com/alvagante/swamp-extensions)
- @keeb/claude-maker — Writes a repo's CLAUDE.md from live state: workflows, method args, query recipes per workflow; 5 pulls: [registry](https://swamp-club.com/extensions/@keeb/claude-maker) · [source](https://github.com/keeb/swamp-claude-maker)
- @puddleworks/migrate-claude-to-codex — Scans Claude Code config and generates AGENTS.md for Codex; 5 pulls: [registry](https://swamp-club.com/extensions/@puddleworks/migrate-claude-to-codex) · [source](https://github.com/mesgme/migrate-claude-to-codex)
- @kea9mfr7zby/bionic — Skill connecting LM Studio Bionic to swamp via a custom agent; 4 pulls: [registry](https://swamp-club.com/extensions/@kea9mfr7zby/bionic)

**Extension maintenance, trust and publishing checks**
- @bixu/wheelshop — Audits npm/jsr dependencies of extension behaviors as a trust gate; surveys and combines community extension parts with attribution; 22,403 pulls: [registry](https://swamp-club.com/extensions/@bixu/wheelshop) · [source](https://github.com/bixu/swamp-extensions)
- @webframp/extension-maintenance — Audits multi-extension repo dependency freshness, quality scores, plans bumps; 101 pulls: [registry](https://swamp-club.com/extensions/@webframp/extension-maintenance) · [source](https://github.com/webframp/swamp-extensions)
- @svendowideit/meta-factory — Scores extension manifest+README 0-100 against deterministic rules; lints definitions against swamp audit timeline; 37 pulls: [registry](https://swamp-club.com/extensions/@svendowideit/meta-factory) · [source](https://github.com/svendowideit/swamp-extensions)
- @puddleworks/release-fingerprint — Runs publish dry run and returns version, commit, tree state, hash, warnings; 35 pulls: [registry](https://swamp-club.com/extensions/@puddleworks/release-fingerprint) · [source](https://ampcode.com/@puddleworks/release-fingerprint)
- @puddleworks/swamp-extension-checker — Reports licence file and SPDX name; 34 pulls: [registry](https://swamp-club.com/extensions/@puddleworks/swamp-extension-checker) · [source](https://github.com/puddle-works/swamp-extension-checker)
- @puddleworks/marsh — Records which Deno permissions each behavior's code can reach vs what swamp grants (MARSH); 23 pulls: [registry](https://swamp-club.com/extensions/@puddleworks/marsh) · [source](https://ampcode.com/@puddleworks/marsh)
- @taylor/swamp-training — Retests a training deck's swamp commands against each new release CLI; 23 pulls: [registry](https://swamp-club.com/extensions/@taylor/swamp-training) · [source](https://github.com/taylorific/swampworks)
- @puddleworks/readme-walkthrough — Pulls extension into throwaway repo and runs README setup commands as written; 12 pulls: [registry](https://swamp-club.com/extensions/@puddleworks/readme-walkthrough) · [source](https://ampcode.com/@puddleworks/readme-walkthrough)
- @puddleworks/collective-quality — Lists a collective's extensions with registry quality grade, worst first; 10 pulls: [registry](https://swamp-club.com/extensions/@puddleworks/collective-quality) · [source](https://ampcode.com/@puddleworks/collective-quality)
- @bixu/invariant-encoding-check — CI check that fails when a changed extension behavior leaves a known invariant unencoded in its zod schema; 8 pulls: [registry](https://swamp-club.com/extensions/@bixu/invariant-encoding-check) · [source](https://github.com/bixu/swamp-extensions)
- @puddleworks/skill-library-check — Checks SKILL.md files against six rules; 6 pulls: [registry](https://swamp-club.com/extensions/@puddleworks/skill-library-check) · [source](https://ampcode.com/@puddleworks/skill-library-check)
- @puddleworks/extension-upgrade-reach — Per-behavior reach added/dropped by a newer extension version (MARSH permissions); 3 pulls: [registry](https://swamp-club.com/extensions/@puddleworks/extension-upgrade-reach) · [source](https://ampcode.com/@puddleworks/extension-upgrade-reach)

**Registry research and release logs**
- @mgreten/release-adoption — Captures release notes and CLI surfaces, diffs upgrades, inventories repo fleets; 45 pulls: [registry](https://swamp-club.com/extensions/@mgreten/release-adoption) · [source](https://github.com/meagerfindings/mgreten-swamp-extensions)
- @mgreten/extension-radar — Ranks swamp registry search exports into preference-driven discovery reports; 38 pulls: [registry](https://swamp-club.com/extensions/@mgreten/extension-radar) · [source](https://github.com/meagerfindings/mgreten-swamp-extensions)
- @twonines/extension-index — Crawls registry, embeds metadata, hybrid search; 33 pulls: [registry](https://swamp-club.com/extensions/@twonines/extension-index) · [source](https://codeberg.org/twonines/swamp-extensions)
- @svendowideit/extension-releases — Append-only log of extension releases captured from registry every few hours; 20 pulls: [registry](https://swamp-club.com/extensions/@svendowideit/extension-releases) · [source](https://github.com/svendowideit/swamp-extensions)

**Run triage and observability of Swamp itself**
- @sntxrr/swamp-triage — Walks @swamp/method-summary history to where a target broke; classifies auth/unreachable/timeout/config with next steps. 166 pulls; 166 pulls: [registry](https://swamp-club.com/extensions/@sntxrr/swamp-triage) · [source](https://github.com/sntxrr/swamp-triage)
- @magistr/swamp-watch — Compares declared trigger.schedule against run history per workflow; emits Prometheus metrics; flags workflows a server is missing; 54 pulls: [registry](https://swamp-club.com/extensions/@magistr/swamp-watch) · [source](https://github.com/umag/swamp-workspace)
- @sntxrr/swamp-version — Reports swamp version drift on hosts; never updates; 54 pulls: [registry](https://swamp-club.com/extensions/@sntxrr/swamp-version) · [source](https://github.com/sntxrr/swamp-version)
- @henryrennerv/swamp-telemetry-audit — Behavior plus report turning captured swamp CLI telemetry into a repeatable audit; 41 pulls: [registry](https://swamp-club.com/extensions/@henryrennerv/swamp-telemetry-audit) · [source](https://github.com/henry-renner-v/swamp-extensions)
- @tituscapilnean/automation-check — CEL checks over another behavior's latest and previous data; fails run on errors; 38 pulls: [registry](https://swamp-club.com/extensions/@tituscapilnean/automation-check) · [source](https://github.com/tituscapilnean/swamp-automation-check)
- @club_aqua_back_deck/sentry-telemetry — Sends swamp traces and logs to Sentry via OTLP plus at-most-once metrics through a behavior; 34 pulls: [registry](https://swamp-club.com/extensions/@club_aqua_back_deck/sentry-telemetry) · [source](https://github.com/stolinski/swamp-sentry)
- @puddleworks/workflow-guardrails-check — Lists workflows that don't declare maxWallClock or maxReruns; 11 pulls: [registry](https://swamp-club.com/extensions/@puddleworks/workflow-guardrails-check) · [source](https://ampcode.com/@puddleworks/workflow-guardrails-check)
- @puddleworks/run-usage-log — Keeps long-term record of every workflow/behavior run beyond swamp history; 10 pulls: [registry](https://swamp-club.com/extensions/@puddleworks/run-usage-log) · [source](https://ampcode.com/@puddleworks/run-usage-log)

**Serve and worker health and setup**
- @svendowideit/swamp-serve — One re-runnable workflow installs swamp serve as systemd user unit with Caddy HTTPS routes and OTLP; 35 pulls: [registry](https://swamp-club.com/extensions/@svendowideit/swamp-serve) · [source](https://github.com/svendowideit/swamp-extensions)
- @svendowideit/swamp-worker — Enlists a host as swamp worker: install, unit, enrollment token; 20 pulls: [registry](https://swamp-club.com/extensions/@svendowideit/swamp-worker) · [source](https://github.com/svendowideit/swamp-extensions)
- @puddleworks/serve-health — Says if swamp serve is healthy, down or crash-looping; 17 pulls: [registry](https://swamp-club.com/extensions/@puddleworks/serve-health) · [source](https://ampcode.com/@puddleworks/serve-health)
- @webframp/exe-dev/swamp-serve-fleet — Bootstraps swamp serve orchestrator and remote worker fleet on exe.dev; 16 pulls: [registry](https://swamp-club.com/extensions/@webframp/exe-dev/swamp-serve-fleet) · [source](https://github.com/webframp/swamp-extensions)
- @puddleworks/serve-env-audit — Names secret-looking env vars of swamp serve without values; 12 pulls: [registry](https://swamp-club.com/extensions/@puddleworks/serve-env-audit) · [source](https://ampcode.com/@puddleworks/serve-env-audit)
- @puddleworks/serve-token-expiry — Warns before swamp serve tokens expire; 10 pulls: [registry](https://swamp-club.com/extensions/@puddleworks/serve-token-expiry) · [source](https://github.com/mesgme/swamp-serve-token-expiry)

**Repo hygiene and traceability**
- @maphew/repo-doctor — Hygiene checks for swamp repos: hardcoded home paths, stale pulled extensions; 92 pulls: [registry](https://swamp-club.com/extensions/@maphew/repo-doctor) · [source](https://github.com/maphew/swamp-extensions.git)
- @owonwo/repo-doctor — Reaps stale runs, prunes worktrees, classifies failures, deletes merged branches; 9 pulls: [registry](https://swamp-club.com/extensions/@owonwo/repo-doctor) · [source](https://github.com/owonwo/swamp-workspaces)
- @puddleworks/trace — Follows requests through build, extension and recipe and flags gaps; 6 pulls: [registry](https://swamp-club.com/extensions/@puddleworks/trace)

**Benchmarks and verification harnesses**
- @webframp/bench-datastore — Throughput and write-stress workflows exercise any datastore with worker-owned models. 266 pulls; 266 pulls: [registry](https://swamp-club.com/extensions/@webframp/bench-datastore) · [source](https://github.com/webframp/swamp-extensions)
- @mgreten/implementer-benchmark — Five bounded synthetic tasks compare coding implementers with isolated hidden verification; 39 pulls: [registry](https://swamp-club.com/extensions/@mgreten/implementer-benchmark) · [source](https://github.com/meagerfindings/mgreten-swamp-extensions)
- @webframp/ci-verification — Runs CI checks against one commit in a throwaway worktree as typed data; 14 pulls: [registry](https://swamp-club.com/extensions/@webframp/ci-verification) · [source](https://github.com/webframp/swamp-extensions)

**Scaffolding, planners and factory bootstraps**
- @keeb/skill-converter — Converts Claude Code skills into swamp workflows, finding registry extensions and scaffolding missing behaviors; 65 pulls: [registry](https://swamp-club.com/extensions/@keeb/skill-converter) · [source](https://github.com/keeb/swamp-skill-converter)
- @jamesakeech/bootstrap — Bootstraps a project with an architecture control plane and the official software-factory engine, capturing content-addressed baselines; 51 pulls: [registry](https://swamp-club.com/extensions/@jamesakeech/bootstrap) · [source](https://github.com/jimmykeech/swamp-extensions)
- @retr0h/golang-starter — Workflow scaffolds a Go project with CI and linters; 40 pulls: [registry](https://swamp-club.com/extensions/@retr0h/golang-starter) · [source](https://github.com/retr0h/swamp-golang-starter)
- @atalanta/meta-factory — A report reads the factory-design interview record and deterministically assembles a software-factory definition; 39 pulls: [registry](https://swamp-club.com/extensions/@atalanta/meta-factory) · [source](https://github.com/Atalanta/swamp-knowledge-work-factory)
- @evrardjp/semantic-orchestrator — Deterministically compiles requested capabilities and facts into standalone workflow drafts with provenance; 32 pulls: [registry](https://swamp-club.com/extensions/@evrardjp/semantic-orchestrator) · [source](https://github.com/evrardjp/swamp-extensions)

**Visualizations and project dashboards**
- @svendowideit/swamp-pulse — Dashboard of Lab issues, commits, releases; 69 pulls: [registry](https://swamp-club.com/extensions/@svendowideit/swamp-pulse) · [source](https://github.com/svendowideit/swamp-extensions)
- @bixu/fanboat — Maps a swamp repo (workflows, behaviors, vaults, types) as one graph rendered as interactive D3 page; 52 pulls: [registry](https://swamp-club.com/extensions/@bixu/fanboat) · [source](https://github.com/bixu/swamp-extensions)
- @shelson/quest-tracker — Parses swamp quest JSON, persists snapshots, guards against XP regression; 42 pulls: [registry](https://swamp-club.com/extensions/@shelson/quest-tracker) · [source](https://github.com/swamp-club/swamp)
- @dougschaefer/swamp-wrapped — Reads repo run history via the swamp CLI and renders a year-in-review story deck; 30 pulls: [registry](https://swamp-club.com/extensions/@dougschaefer/swamp-wrapped) · [source](https://github.com/dougschaefer6/swamp-wrapped)
- @svendowideit/release-train — Dependency graph of owned extensions and what needs publishing; 23 pulls: [registry](https://swamp-club.com/extensions/@svendowideit/release-train) · [source](https://github.com/svendowideit/swamp-extensions)
- @taylor/swamp-diagrams — Draws workflows and behavior state machines as SVG or Mermaid; 19 pulls: [registry](https://swamp-club.com/extensions/@taylor/swamp-diagrams) · [source](https://github.com/taylorific/swampworks)

**Also seen as a secondary shape**
- [@jpisgeek/herdr-swamp-layout](https://swamp-club.com/extensions/@jpisgeek/herdr-swamp-layout), [@jpisgeek/rex-herdr](https://swamp-club.com/extensions/@jpisgeek/rex-herdr), [@keeb/mongodb-stats](https://swamp-club.com/extensions/@keeb/mongodb-stats), [@keeb/swamp-club-lab](https://swamp-club.com/extensions/@keeb/swamp-club-lab), [@maphew/agent-config](https://swamp-club.com/extensions/@maphew/agent-config), [@puddleworks/dredge](https://swamp-club.com/extensions/@puddleworks/dredge), [@puddleworks/obsidian-task-scan](https://swamp-club.com/extensions/@puddleworks/obsidian-task-scan), [@scale-venture-partners/claude-log-digest](https://swamp-club.com/extensions/@scale-venture-partners/claude-log-digest), [@webframp/swamp-adoption](https://swamp-club.com/extensions/@webframp/swamp-adoption)
