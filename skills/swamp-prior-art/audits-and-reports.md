# Shape: Read-only Audits, Checks, Evidence and Reports

Snapshot 2026-12-20. Pull counts and scores are from the registry on that date. Pulls include automatic dependency and auto-resolve fetches, so they measure use by other repos, CI and serve, not merit.

**Use when** you must answer "are we affected, compliant, healthy, current or ready?" without changing anything: CVE and supply-chain exposure, cloud security controls, certificate and credential expiry, backup restorability, cost and quota reports, version drift, repo hygiene, daily operator briefings, and counters sampled over time.

## The shape

```
target list (local, container, image, SSH hosts, accounts x regions, repos)
  → read-only method per target: one resource per target with a verdict, reasons and what it did NOT check
  → verdict vocabulary that never defaults to clean: unknown, check-vendor, needs-privilege, error
  → report extension renders the resources worst-first as { markdown, json }
  → optional: assert steps in a workflow, notify on change, a separate mitigate method with dryRun true
```

Real code, trimmed from `@swamp/cve/sshole` ([source](https://github.com/swamp-club/swamp-extensions/tree/main/cve/sshole)). The behavior writes one `status` per target and names its report as a default; the report reads only the handles the method just wrote.

```ts
// extensions/models/sshole.ts  (model spelling: see reference/behaviors.md)
export const model = {
  type: "@swamp/cve/sshole",
  version: "2026.11.05.2",
  globalArguments: GlobalArgsSchema,            // dockerContainer? dockerImage? (omit both = local machine)
  reports: ["@swamp/cve/sshole-report"],        // runs after every method run
  resources: {
    status: { description: "Whether the target is vulnerable", schema: StatusSchema,
              lifetime: "infinite" as const, garbageCollection: 20 },
  },
  files: {
    log: { description: "Scan execution log", contentType: "text/plain",
           lifetime: "7d" as const, garbageCollection: 5, streaming: true },
  },
  methods: {
    scan: {
      description: "Report whether the target is vulnerable (read-only)",
      arguments: z.object({}),
      execute: async (_args, context) => {
        const t = await openTarget(context.globalArgs, context.logger);
        const status = await scanTarget(makeRunner(t.transport, context.logger), t.label);
        // StatusSchema: verdict "vulnerable" | "not-vulnerable" | "unknown", reasons[], notChecked[], recommendations[]
        const handle = await context.writeResource("status", instanceName(t.label), status);
        return { dataHandles: [handle] };
      },
    },
  },
};

// extensions/reports/sshole_report.ts
export const report = {
  name: "@swamp/cve/sshole-report",
  description: "Reports whether each scanned target is vulnerable",
  scope: "method",
  execute: async (context) => {
    // A definition can require this report on any type: return empty for anything else.
    if (String(context.modelType) !== "@swamp/cve/sshole") return { markdown: "", json: {} };
    const results = [];
    const isStatus = (h) => h.specName === "status" || h.metadata?.tags?.specName === "status" || h.tags?.specName === "status";
    for (const h of context.dataHandles.filter(isStatus)) {
      const raw = await context.dataRepository.getContent(context.modelType, context.modelId, h.name, h.version);
      if (raw) results.push(JSON.parse(new TextDecoder().decode(raw)));
    }
    if (results.length === 0) return { markdown: "", json: {} };
    const ORDER = ["vulnerable", "unknown", "not-vulnerable"];       // worst first
    results.sort((a, b) => ORDER.indexOf(a.verdict) - ORDER.indexOf(b.verdict));
    let md = `${results.length} target(s) scanned\n\n`;
    for (const r of results) {
      md += `## ${r.target} — ${r.verdict}\n${r.summary}\n`;
      if (r.notChecked.length) md += `_Not checked: ${r.notChecked.join("; ")}._\n`;
    }
    return { markdown: md, json: results.map((r) => ({ target: r.target, verdict: r.verdict })) };
  },
};
```

Manifest lists both: `models: [sshole.ts]` and `reports: [sshole_report.ts]`. Report scopes (`method`, `workflow`, behavior) and wiring are in `../building-with-swampclub/reference/extensions.md`. Use `scope: "workflow"` when one report must join every step of a run.

## Variants

- **CVE rapid-response scanner.** One extension per advisory on [swamp-club.com/cve](https://swamp-club.com/cve), each with only the methods its bug needs. The fleet scanners (dirtyfrag, emudhra, http2shell, java4shell, php-rce, tailworm) add `scanFleet`, which takes `--input hosts=user@a,b,c` with `--global-arg sshUser`/`sshKey`, and `mitigate`, which defaults to `dryRun: true`; emudhra's only connects to hosts whose key is already known. Most `scan` methods need no root and leave nothing on the target; most take `dockerContainer`/`dockerImage` (dirtyfrag has no `dockerImage`). sshole is scan-only and needs root to read `/etc/shadow` for a definite verdict ([sshole](https://swamp-club.com/cve/sshole)). mini-shai-hulud reads lockfiles only. Eight advisory scanners plus `@swamp/cve/researcher`; advisories went out 0-4 days after disclosure (PHP RCE same day, Java4Shell next day, HTTP2Shell four days). See the [eMudhra page](https://swamp-club.com/cve/emudhra) for the full five-step flow.
- **Lockfile and advisory lookups.** No host access: `@swamp/cve/mini-shai-hulud` checks a lockfile against a known-bad list; `@hmcrum/cve-scan` and `@hmcrum/eol-lifecycle` ask NVD, CISA KEV and endoflife.date for citable answers instead of an LLM.
- **Fleet fan-out in one locked execution.** One `scan` method loops `profiles × regions` and writes one finding per object plus a `scan_error` row per unassessable pair, instead of aborting (`@jentz/aws-default-sg-audit`, `@jentz/aws-iam-role-audit`, `@webframp/aws/service-quotas`).
- **Report extension over upstream rows.** A separate report package with no API access shapes another behavior's rows into a worklist (`@jentz/*-report`, `@jentz/triage-snapshot`, `@stateless/table-report`). `@webframp/operator-briefing` dispatches each workflow step by `modelType` to a normalizer and emits one stable JSON contract: "observe once, render many".
- **Proof-ranked readiness.** Rank by what has been proven, not by what ran. `@sntxrr/restic-repository` runs freshness, check, read-data verify, a dump canary and a size-capped restore drill; `@sntxrr/restic-readiness` ranks repos and treats a rung that never ran as a finding.
- **Snapshot and diff.** Key resources by stable identity (IP and port, finding id) so each run is a new version and "new since last run" is a data query (`@jeremy/nmap`, `@17xande/staticcheck`, `@dodgy-cloud/dnsrecon`).
- **Metric samplers.** A scheduled read whose value is the version history of one data name: @reset ships about 35 ("record Steam players / npm downloads / Forgejo issues over time"); `@maphew/club-pulse` diffs samples into buckets; `@stack72/ubiquity` collects hourly UniFi traffic. Pin explicit timestamps in queries so stored evidence is reproducible (`@dieter/prometheus`, `@aaronge/fleet-health-loki`).
- **Evidence and provenance records.** Append-only, checksummed, recommendation-only records with no authority to act (`@vcjdeboer/session-record`, the @mgreten observation and lineage records, `@dieter/rust-security-catalog` binding review decisions to content hashes).
- **Watch from outside.** Observe a public surface the way a user sees it and state what the check does not prove (`@jayr/woo-checkout-watch`: payment options offered, not payments succeeding; `@skunk-ape/is-it-us` reads provider status pages before assuming a local fault).
- **Collect, then assert.** Data steps gather state, `assert` steps judge it with a severity, the runner picks `--fail-on`. See `../building-with-swampclub/reference/workflows.md`. `@dataverket/platform-health` fails the workflow when one dependency is down.

## Field lessons

- Never report clean by default. An unreachable host is `error` or `unreachable`; an unread CPU flag is `unknown`; a distro build below the upstream fix that no tracker marks fixed is `check-vendor`. Swamp Club CVE pages: [java4shell](https://swamp-club.com/cve/java4shell), [php-rce](https://swamp-club.com/cve/php-rce-2026-10).
- Say what you could not check. The http2shell scanner on a distroless image lists "OS packages, .NET, curl, lockfiles and processes were not" checked. [http2shell](https://swamp-club.com/cve/http2shell). The sshole scanner returns `unknown`, never `not-vulnerable`, when it lacks root to list `*` accounts ([manifest](https://github.com/swamp-club/swamp-extensions/tree/main/cve/sshole)).
- A scanner that returns clean on a layout it did not search is worse than one that errors. Working out what to scan was the hard part. @mellens on `@puddleworks/hidden-text-check`: 15 adversarial review rounds, 40 findings in the first 14 (reported); the misses were instruction files outside the consumer layout and case-insensitive filesystems. [write-up](https://jei.beehiiv.com/p/prompts-in-software-out-efab09c8b08a1587)
- Turn each adversarial finding into a regression test that fails on the old code. @mellens. [write-up](https://jei.beehiiv.com/p/hidden-in-plain-text-7f891e12241e3fa7)
- Ship mitigations separately and dry-run by default. Missing sudo yields `needs-privilege` plus a saved script; containers are never patched in place, the method reports the image rebuild. Swamp Club. [emudhra](https://swamp-club.com/cve/emudhra), [http2shell](https://swamp-club.com/cve/http2shell)
- Write a failure as data instead of throwing, so a failed run still leaves a record. `@jamesakeech/pocket-id` separates unreachable host, bad key and non-admin key; @jpisgeek keeps explicit fresh/stale/unknown/unavailable/error states (`@jpisgeek/inventory-coverage`). Reports should not throw either: `@jentz/aws-default-sg-audit-report` counts and skips bad artifacts and sets a `degraded` flag ([registry](https://swamp-club.com/extensions/@jentz/aws-default-sg-audit-report)).
- Report unmeasurable values as unavailable, not zero. `@mgreten/software-factory-flow-metrics`; `@webframp/operator-briefing` renders a `collected: false` fetch as "unavailable".
- Separate expiry from outage, and root cause from cascade. `@sntxrr/credential-expiry`; `@webframp/aws/cfn-diagnostics`.
- Keep audit types read-only and ship write types beside them. `@webframp/aws/cfn-diagnostics` vs `cfn-operations`; `@sntxrr/openwebui` "never upgrades"; `@sntxrr/restic-repository` refuses every restic write and never takes a lock.
- Ask an API, not an LLM, for citable answers. This rests on one author: @hmcrum on `@hmcrum/juniper-policy` calls an LLM's answer "an impression ... never citable".
- Capture codebase facts once in a report, then ask the agent questions against the report, not the repo. @evrardjp. [write-up](https://www.tlaas.eu/blog/learning-codebases-with-swamp-reports-and-agents/)
- Replay a recon skill against known incidents before trusting it. @sntxrr: 3 of 3 historical incidents, 3 min vs 30-90 min (reported). [write-up](https://blog.sntxrr.dev/ai-doesnt-replace-on-call-judgment/)
- An agent asked to check an outage without a workflow checked three alarms and missed the metric with the spike; a workflow that pulls the metrics every run stopped missing it. @webframp. [write-up](https://webframp.com/posts/seven-months-with-swamp/)
- Expect pagination noise in inventory diffs. @webframp: a 69% S3 "drift" was a pagination artifact. [write-up](https://webframp.com/posts/drift-detection-as-composition/)

## Flagships

**@swamp/cve/emudhra and the @swamp/cve family** ([registry](https://swamp-club.com/extensions/@swamp/cve/emudhra), [source](https://github.com/swamp-club/swamp-extensions/tree/main/cve), 502 pulls; dirtyfrag 1,596). One extension per advisory, each `models` + `reports`, each with a page that walks from "am I affected?" to a fix; the fleet scanners go through `scanFleet` to `mitigate`. emudhra judges each compromised CA with the verifier the host's clients use (`openssl verify`, `security verify-cert`, CryptoAPI), checks runtimes that bundle their own roots, and on macOS saves a deny-trust script rather than change trust over SSH. Read it for the verdict vocabulary, the "what was not checked" list and the dry-run mitigation contract. The sketch above is the smallest sibling, sshole, which has only `scan`: do not call `scanFleet` or `mitigate` on it.

**@sntxrr/restic-repository + @sntxrr/restic-readiness** ([registry](https://swamp-club.com/extensions/@sntxrr/restic-readiness), [source](https://github.com/sntxrr/swamp-restic), 87 and 84 pulls). A strictly read-only behavior validates one repository from a neutral host up a ladder of proofs; a separate workflow-scope report joins every repository step in a run into one ranked list. Read it for the split between collector and report, and for ranking by proven restorability.

**@jentz/aws-default-sg-audit + -report** ([registry](https://swamp-club.com/extensions/@jentz/aws-default-sg-audit), [source](https://github.com/jentz/swamp-extensions), 38 and 33 pulls). One `scan` fans out over profiles and regions, calls only `Describe*` and `sts:GetCallerIdentity`, and emits a remediation-safety verdict per group (`compliant`, `safe_to_remediate`, `in_use_needs_migration`) plus `scan_error` rows. The report groups coverage gaps (`needs-aws-sso-login`, `blocked-by-SCP-IAM`, `transient-network`). Read it for coverage gaps as first-class output.

Full list: `projects/audits-and-reports.md`.

Related shapes: `hosts-and-devices.md` (fleet transport), `discovery-and-drift.md` (snapshot and diff), `fuse-and-score.md` (combine several audits into one score), `gates-and-approvals.md` (dry-run mitigation, assert steps), `notify-and-webhooks.md` (alert only on change).
