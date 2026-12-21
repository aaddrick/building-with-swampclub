# Shape: Gates, Approvals and Verification

Snapshot 2026-12-20. Pull counts and scores are from the registry on that date.

**Use when** something must be checked, signed off or proven before or after it happens: a production rollout, a destructive migration, a firewall or DNS change, a deletion sweep, a social post or mass email, an agent's code change, a merge, a release pin, a CVE mitigation on a fleet.

## The shape

```
preflight guard (fail closed: right account, right identity, right state)
  → plan / dry run: write what WOULD change as data (diff, plan id, digest)
  → assert steps judge the plan with a severity        ← code decides, not the agent
  → manual_approval (timeout) bound to that exact plan  ← a human decides
  → apply only the approved plan id / digest, guarded so a re-run is a no-op
  → read back and assert the world changed; persist the verdict
```

Swamp gives you three gate primitives. Pick by who decides:

| Primitive | Decides | Holds for | Reference |
|---|---|---|---|
| Pre-flight `checks` on a type | Code, before a mutating method | Every local caller, unless run with `--skip-check(s)`; skipped on remote workers | `../building-with-swampclub/reference/behaviors.md` |
| `assert` step | Code, on collected data, with a severity | That workflow | `../building-with-swampclub/reference/workflows.md` |
| `manual_approval` step | A person, out of band | That run (binding only through `swamp serve`) | `../building-with-swampclub/reference/workflows.md` |

A lifecycle on the type is the fourth option when the gate is "this method is wrong in this stage" (`lifecycles-and-state-machines.md`). For a gate no flag bypasses, use a lifecycle: `--skip-checks` does not bypass it (`../building-with-swampclub/reference/lifecycles.md`).

Sketch: collect, then assert, then approve, then apply the reviewed plan. Gate syntax is from the manual's how-to (https://swamp-club.com/manual/how-to/gate-a-workflow-with-manual-approval) and assert syntax from https://swamp-club.com/manual/how-to/verify-infrastructure-with-assert-steps. Behavior names, methods and attribute fields in `<angle brackets>` are placeholders.

```yaml
jobs:
  - name: change
    steps:
      - name: guard-context               # fail closed before any write (cf. @jentz/aws-context-guard)
        task: { type: behavior, behavior: <context-guard>, methodName: <check> }
      - name: plan
        dependsOn: [{ step: guard-context, condition: { type: succeeded } }]
        task:
          type: behavior
          behavior: <target>
          methodName: <plan>              # writes a plan resource: diff, digest, risk lines
      - name: plan-is-safe
        dependsOn: [{ step: plan, condition: { type: succeeded } }]
        task:
          type: assert
          expr: data.latest("<target>", "plan").attributes.<riskyLines> == 0
          message: "Plan touches lines the policy refuses"
          severity: high
      - name: approve
        dependsOn: [{ step: plan-is-safe, condition: { type: succeeded } }]
        task:
          type: manual_approval
          prompt: "Plan reviewed. Apply it?"
          timeout: 3600                   # a stale approval is refused
      - name: apply
        dependsOn: [{ step: approve, condition: { type: succeeded } }]
        # skip when this plan was already applied; `.?` because 'applied' does not exist on the first run
        guard: "${{ data.latest('<target>', 'applied').?attributes.?<digest>.orValue('') == data.latest('<target>', 'plan').attributes.<digest> }}"
        task:
          type: behavior
          behavior: <target>
          methodName: <apply>
          inputs:
            planDigest: ${{ data.latest("<target>", "plan").attributes.<digest> }}   # apply refuses any other plan
      - name: verify
        dependsOn: [{ step: apply, condition: { type: succeeded } }]
        task:
          type: assert
          expr: data.latest("<target>", "readback").attributes.<matchesPlan> == true
          message: "Read-back does not match the approved plan"
          severity: high
```

Run it, then decide out of band: `swamp workflow approve <wf> approve --reason "..."` or `swamp workflow reject <wf> approve --reason "..."`, then `swamp workflow resume <wf>`. Approve records a decision; only resume runs the rest.

## Variants

- **Dry run by default**: write methods take `dryRun: true` unless the caller passes `--input dryRun=false`; missing privilege yields `needs-privilege` plus a saved script. The `@swamp/cve/*` `mitigate` methods, `@goodcraft/github`, `@sntxrr/cloudflare-cf`, `@shrug/listmonk`.
- **Plan id or digest passed back**: plan writes a plan with an id or sha256; apply acts only when that exact id, digest or head commit comes back. `@vcjdeboer/opentofu` (plan sha256 matches, HEAD unchanged, plan fresh), `@puddleworks/issue-rehome`, `@puddleworks/github-pr-merge`, `@mgreten/s3-backup-retention`.
- **Refuse risky lines unless allowed**: the plan step itself refuses, then apply runs with a backup. `@lstrandos/vppcfg`.
- **Fail-closed preflight**: the first workflow step checks the account, profile or token scope. `@jentz/aws-context-guard`; `@bmonty/tastytrade-readonly` refuses a token with trade scope.
- **Certify agent output in code**: changed paths, file and line budgets, ignored state untouched, every cited line real. The agent can propose; it cannot pass its own gate. `@mgreten/packet-certifier`, `@mgreten/pr-tour`, `@mgreten/contained-git-write`, `@vcjdeboer/session-write` (the AI fills only typed slots of a frozen template).
- **Agent oath as data**: the agent must record an attestation; a later step asserts it exists. `@atalanta/attestation`.
- **Test evidence as the gate**: a test must fail on base and pass on candidate; evidence is pinned to a commit. `@puddleworks/test-proves-change`, `@mgreten/test-evidence-validator`, `@jeremy/mere-pins` (canary build before a release pin).
- **Cooling period and keep tag**: an executor consumes a scorer's candidates only after they age, skips anything tagged keep, and caps each run. `@lint/media-cleaner`, `@lint/tv-cleaner`, `@lint/image-updater`.
- **Chat or device approval**: a bot decides `manual_approval` gates through the serve action API (Telegram buttons), or a Stream Deck approves deploys. `@owonwo/serve-gate`; @sntxrr's [Stream Deck video](https://www.youtube.com/watch?v=Mb8yF4Vlaak).
- **Human review canvas**: a local web form the human gates while the agent keeps working. `@stateless/review`.
- **Recommendation-only**: the behavior writes a recommendation or decision dossier and has no authority to act; a human decision is recorded against the exact dossier version. `@mgreten/decision-record`, `@mgreten/approval-gate`, `@mgreten/agent-system-review`.
- **Deterministic content gate**: rule-based classifiers, not LLM judgment, for forbidden identifiers or voice kill-lists. `@stateless/redaction`, `@dougschaefer/writing-voice`.

## Field lessons

- Put the gate between prepare and commit; make the commit step depend on the gate with `succeeded`; set `timeout` when approval value decays. Manual, [gate how-to](https://swamp-club.com/manual/how-to/gate-a-workflow-with-manual-approval) and [suspension](https://swamp-club.com/manual/explanation/understanding-workflow-suspension).
- A gate binds only under `swamp serve`; a local runner controls its own process and can skip it. `run` implies `approve` by default, so deny `approve` to runners for separation of duties. Manual, [security model](https://swamp-club.com/manual/explanation/security-model), [authorization](https://swamp-club.com/manual/reference/swamp-serve/authorization#run-implies-approve).
- The agent can propose but never approve. @mellens ([post](https://jei.beehiiv.com/p/prompts-in-software-out-a144626905cc1140)); @magistr: "the agent never grants it to itself" ([post](https://magistr.me/blog/the-loop-that-built-itself/)). The green gate is a deterministic check, never a self-report (`@magistr/swamp-go-brr` uses a network-less container's exit code).
- Never chain through a human gate in one shell block; pause before the gate. @magistr, same post.
- Validation checks workflow structure, not CEL. Assert expressions that would fail every real teardown passed `validate`. Test asserts against real data. @mgreten, [trust but assert](https://matgreten.dev/posts/trust-but-assert/). Assert `expr` is raw CEL; do not wrap it in `${{ }}` (manual).
- Use assert steps against a step that "succeeds" while the world did not change, and persist the result so a false negative is caught in minutes. @mgreten, same post. A FreeIPA cert method returned success on a no-op ([thepotato.tech](https://thepotato.tech/posts/swamp-as-a-service/)); a base Tailscale type sent an empty PATCH and reported success (`@sntxrr/tailscale-external-acl-management`). Read back after every write.
- Do not hide data-contract errors with `allowFailure: true`; one PR set had params arriving as the literal `"${{ aws_region }}"`. @webframp, [gist](https://gist.github.com/webframp/dd9b7f899dd325d5708d398b8f1e90fc).
- Downstream tests should return `blocked`, not fail, when an upstream step failed; cascades hide the root cause. @mgreten, [e2e testing](https://matgreten.dev/posts/swamp-e2e-testing/).
- Gate a prototype-first flow with a tree-identity check: the PRs must hash to the approved prototype tree. Reported: the test harness caught 8 defects static validation missed. @mgreten, [post](https://matgreten.dev/posts/the-constraint-that-outlived-itself/).
- Put explicit approval before any step that notifies many people, plus a summary mode for big batches; a workflow that learned from small runs tagged a whole SDR team (a Claude Code workflow, not Swamp; the lesson transfers). @tituscapilnean, [post](https://tituscapilnean.ro/posts/agent-tagged-the-whole-sdr-team/).
- Black-box acceptance tests against the built binary catch seam bugs that unit tests miss: about 2,000 UAT runs, 80 caught real defects (reported). An agent must never weaken an acceptance test to match current behavior unless a human asks. @stack72, [post](https://stack72.dev/your-agent-written-tests-arent-real-tests/), [post](https://stack72.dev/black-box-tests-are-your-most-valuable-asset/).
- Over-gating has a cost: a fully certified factory made a ~240-line PR take ~2 days (reported); the author scaled back to "reviewable draft". @mgreten, [post](https://matgreten.dev/posts/scaling-back-the-software-factory/).
- One practitioner skipped `manual_approval` entirely and gated on GitHub labels, so every run completes cleanly: he did not want "a long-lived suspended run sitting around waiting on me for hours". Consider this when the decider is slow and async. mcginniscommawill.com, [post](https://mcginniscommawill.com/posts/2026-07-15-swamp-club-deterministic-agent-automation/).
- Don't choose the gated action by reading `methodName` from data: `methodName` and `behaviorType` resolve at run start, so the first run fails on missing data and later runs silently use the previous run's pick. Dispatch with a guard per action, or a `workflow` task whose `workflowIdOrName` comes from data (that resolves when the step runs). Manual, [workflows reference](https://swamp-club.com/manual/reference/workflows); checked on swamp 20261220.234414.0. `@webframp/triage-github-actions` sets `methodName` this way, so don't copy that part.
- Never pass a secret as a resume input; store it in a vault while the run is suspended and pass the key name. Manual, [gate how-to](https://swamp-club.com/manual/how-to/gate-a-workflow-with-manual-approval#supply-a-secret-when-resuming).

## Flagships

**`@swamp/cve/*` `mitigate` methods** (official; `@swamp/cve/dirtyfrag` 1,596 pulls). The advisory scanners pair `scan`/`scanFleet` with a `mitigate` method that is `dryRun: true` by default; real changes need `--input dryRun=false`. The emudhra mitigation connects only to SSH hosts whose key is already known (run `scanFleet` first), and missing root or sudo yields `needs-privilege` plus a saved `mitigationScript` ([emudhra advisory](https://swamp-club.com/cve/emudhra)). Read it for dry-run-first as a method default rather than a convention. [advisory](https://swamp-club.com/cve/dirtyfrag) · [registry](https://swamp-club.com/extensions/@swamp/cve/dirtyfrag) · [source](https://github.com/swamp-club/swamp-extensions)

**`@mgreten/packet-certifier`** (732 pulls). Certifies that an agent's implementation packet changed only approved git paths, stayed within file and line budgets, and left ignored runtime state alone. The software factory runs it before a unit may move on. Read it together with the author's scale-back post: the certifier worked, and the overall factory became too strict. [registry](https://swamp-club.com/extensions/@mgreten/packet-certifier) · [source](https://github.com/meagerfindings/mgreten-swamp-extensions) · [post](https://matgreten.dev/posts/scaling-back-the-software-factory/)

**`@vcjdeboer/opentofu`** (10 pulls). Stores an OpenTofu plan outside the repo as a sha256 plus a summary; `apply` runs that exact plan only when the sha matches, HEAD is unchanged and the plan is fresh. Small and complete: the cleanest example of binding an approval to an artifact. [registry](https://swamp-club.com/extensions/@vcjdeboer/opentofu) · [source](https://github.com/vcjdeboer/swamp-opentofu)

Full list: `projects/gates-and-approvals.md`.

Related shapes: `agents-in-workflows.md` (gating an agent's verdict), `lifecycles-and-state-machines.md` (stage gates that hold for every caller).
