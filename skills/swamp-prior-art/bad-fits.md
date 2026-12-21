# Known Bad Fits

Snapshot 2026-12-20. Uses of Swamp that people tried and reported as failures, plus the manual's explicit warnings. Numbers are author-reported.

**The evidence is thin.** Almost every write-up comes from Swamp Club staff, customers or community enthusiasts, and the Feed that surfaces them is curated by Swamp Club. As of the snapshot no independent critical review was found, and web searches for Hacker News, Reddit and Lobsters threads on Swamp returned nothing. No published case was found of a team abandoning Swamp for Terraform, Ansible, n8n or an agent-only approach; the one migration story runs toward Swamp ([n8n to Swamp](https://gist.github.com/sock-lint/9dedd1b27938552bc4ca59c702e6a2c5)). Most entries below are failures *inside* Swamp use, not reasons to avoid it. Do not read the absence of an entry as proof that a use works.

The headlines also appear in `INDEX.md`. This file holds the evidence and the better approach.

## Swamp in general

- **A one-line cron job or a stable short script**: moving it into Swamp. A third-party tutorial calls this overkill: "If a short shell script already handles a stable task reliably, leave it alone" ([flaviocopes.com](https://flaviocopes.com/swamp/)). Instead: adopt Swamp when the job spans systems, needs history, or is shared.
- **Open-ended, exploratory work**: forcing a one-off investigation into a workflow. A practitioner who argues against agent loops still keeps them for exploratory problems ("loops aren't always wrong", [compositecode.blog](https://compositecode.blog/2026/07/15/loop-engineering-is-mostly-just-broken-sdlc-wearing-a-costume/)). @mgreten: use the harness (Amp, Claude Code, Codex) for novel work and Swamp as the runtime for repeated work ([post](https://matgreten.dev/posts/amp-is-the-harness-swamp-is-the-runtime)). Instead: explore in the harness, then encode the repeatable part as behaviors.
- **A general-purpose agent as the runtime**: running a local agent (Hermes) with tools and constraining it with Swamp. Its model decided an air-quality alert should sound the camera sirens at night; the author called the approach "backwards" and shut it down (@mgreten, [post](https://matgreten.dev/posts/amp-is-the-harness-swamp-is-the-runtime)). Instead: make the LLM touch points as small as possible inside behaviors (`agents-in-workflows.md`).
- **Wrapping a CLI or API in `command/shell`**: or going around a behavior with raw curl, aws or kubectl. The CLAUDE.md that `swamp repo init` writes forbids it ("ONLY for ad-hoc one-off shell commands, NEVER for wrapping CLI tools", [jhuntwork/swamp-extensions](https://github.com/jhuntwork/swamp-extensions)), and agents still default to it: "In every workflow I've created, the LLM defaulted to shell scripts" (@evrardjp, [tlaas.eu](https://www.tlaas.eu/blog/first-article-on-swamp-and-ai/)). Instead: a typed behavior, or add the missing method to the behavior that covers the domain. Tell the agent explicitly.
- **Building before searching the registry**: Claude proposed shell scripts and nearly skipped an existing, featureful libvirt extension (@evrardjp, [tlaas.eu](https://www.tlaas.eu/blog/my-experience-with-swamp-extensions/)). Instead: `swamp extension search` and `swamp behavior type search` first ([manual](https://swamp-club.com/manual/tutorials/publish-an-extension#check-the-registry-first)).
- **Grepping `.swamp/` for data**: generated CLAUDE.md rule against `find` or grep on `.swamp/` ([jhuntwork/swamp-extensions](https://github.com/jhuntwork/swamp-extensions)). Instead: `swamp data query` and CEL.
- **Procedure kept in skills and prompts**: an agent drove CloudFormation and Terraform through skills; "it kept failing", and each fix went into prose "where the next run was free to ignore it" (@webframp, [seven months](https://webframp.com/posts/seven-months-with-swamp/)). Instead: put the procedure in behavior methods; a method runs the same way after the next model upgrade.
- **Reusing someone else's workflow unchanged**: `@mgreten/markdown-blog` failed on different frontmatter and assumptions; "10 minutes experimenting was enough to make me decide to go my own way", rebuilt in a few hours ([blog.fi.gy](https://blog.fi.gy/telling-swamp-what-i-want)). Expect parallel, overlapping extensions for one product. Instead: read community extensions as examples; pull a type when its contract fits, and write your own workflow.
- **One workflow that owns everything**: one service workflow owned VM, OS, Docker, proxy, certificates and app, so every shared change touched every workflow; the author rebuilt around a VM pool, a capability catalogue and a planner (@evrardjp, [tlaas.eu](https://www.tlaas.eu/blog/lab-infrastructure-with-swamp/)). Instead: split substrate from service and let behavior output be the contract between layers.
- **Treating type-check and the quality score as validation**: only running the real API path caught a serverless restriction (@mfbaig35r, [canonical.agency](https://canonical.agency/essays/what-four-hours-of-human-ai-engineering-actually-ships)); a grade of A/100% still listed 38 of 258 arguments on the registry page (@reset, reported, [reset.dev](https://reset.dev/blog/what-the-swamp-registry-reads/)). Instead: smoke-test every behavior against a real target, and test that the registry reads your argument source.
- **Naming a behavior file `*_test.ts`**: the loader skips it, consumers see 0 behaviors, and the agent kept reassuring that all was fine; 7 releases on day one chasing it (@alvagante, reported, [example42.com](https://example42.com/blog/2026/05/20/hands-in-the-swamp/)). Instead: keep `_test.ts` for tests only.
- **Testing the source, not the bundle**: an npm dependency (Jimp) broke silently once bundled (@alvagante, [blog](https://alvagante.com/ai-engineer/blog/2026-06-25-building-abnormalia-with-swamp-2/)). Instead: pin explicit `npm:` versions and test the bundle.
- **Parallel calls to one behavior**: steps targeting the same behavior wait on its lock and run one at a time, and time out only if a method outlasts the lock timeout (generated CLAUDE.md rule; [manual](https://swamp-club.com/manual/how-to/reuse-a-behavior-with-the-factory-pattern)). The factory pattern removes repeated definitions, not the lock. Instead: one fan-out method, or separate behaviors for long parallel work.
- **Shelling out to `swamp` from inside a method**: an awaited `swamp` child on your own behavior is refused with `lock_held_by_parent_run`; two behaviors calling each other wait until `SWAMP_LOCK_TIMEOUT_MS` (default 60 s) ([manual](https://swamp-club.com/manual/how-to/extensions/invoke-behaviors-from-behaviors)). Instead: `context.runModel()`, in one direction only, or chain workflow steps.
- **Long runs from a blocking CLI**: `swamp workflow run` blocks the caller and has no detached mode ([manual](https://swamp-club.com/manual/explanation/the-workflow-execution-model)). Instead: schedules, webhooks or lifecycle triggers on `swamp serve`.
- **`rollbackOnFailure` on methods that touch the outside world**: rollback drops records of resources that still exist ([manual](https://swamp-club.com/manual/explanation/behaviors-types-and-methods)). Instead: let partial writes stand; use rollback only for pure local transforms.
- **Secrets in inputs, literals or `env`**: workflow and resume inputs are persisted in run records and child runs; `env` values are not redacted and serve ships its environment to workers ([manual](https://swamp-club.com/manual/reference/workflows#input-values-are-inert-and-recorded)). Instead: pass a vault and key name and resolve with `vault.get` in the step.
- **Auto-definitions for anything shared**: they are not git-tracked, not searchable and not resolvable by `behavior: <name>` in a workflow; the `behaviorType` + `behaviorName` form creates one ([manual](https://swamp-club.com/manual/explanation/behaviors-types-and-methods)). Instead: commit an explicit definition.
- **Expecting account-free, open-contribution tooling**: since October 2026 `swamp repo init` needs a swamp-club.com account and CI uses `SWAMP_API_KEY` ([flaviocopes.com](https://flaviocopes.com/swamp/)); Swamp is AGPL-3.0 with an extension exception and does not accept outside pull requests (@stack72, [post](https://stack72.dev/the-community-pull-request-is-dead/)). Instead: use collective tokens for CI and serve, store the signin token so CI runs when swamp-club is unreachable ([manual](https://swamp-club.com/manual/explanation/api-key-scoping)), and contribute through `swamp issue`.
- **Uncapped load against shared infrastructure**: an unannounced load test caused about 3 minutes of telemetry ingest overload (@webframp and @keeb, [post](https://webframp.com/posts/six-million-events/), [post](https://keeb.dev/2026/07/22/three-minutes-of-trouble/)). Instead: cap and announce load tests and watch telemetry while they run.

## By shape

### Agents in workflows (`agents-in-workflows.md`)

- **A coordinator agent doing the bookkeeping**: the Garfield code-review skill dispatched 23 sub-agents, used about 4.5M tokens and about 12 minutes per review, and failed open, declaring success with defects left (Swamp team, reported, [case study](https://swamp-club.com/case-studies/code-review-token-reduction), [@adam](https://www.adamhjk.com/blog/a-practical-guide-to-reducing-token-spend/)). Instead: coordination in code, agents only for judgment; the workflow version used about 500K tokens, 6.5 minutes and 3 agents, and failed closed.
- **An agent with tools, private data and outbound messages**: a personal agent hit the lethal trifecta and was disabled overnight (@adam, [post](https://www.adamhjk.com/blog/avoiding-the-lethal-trifecta-with-swamp/)). Instead: 8 reusable behaviors with one tool-less LLM call, schema validation and deterministic sanitization.
- **Investigation without a workflow**: an agent checked three alarms, declared the service healthy and missed the metric that held the cold-start spike (@webframp, [post](https://webframp.com/posts/seven-months-with-swamp/)). Instead: a workflow that pulls the same metrics every run.
- **Agent loops on a cadence (plan, act, reflect)**: argued, not measured: loops re-litigate work and let failure slosh around ([compositecode.blog](https://compositecode.blog/2026/07/15/loop-engineering-is-mostly-just-broken-sdlc-wearing-a-costume/)). Instead: decompose along data flow so a failure is one stage.

### Gates and approvals (`gates-and-approvals.md`)

- **Trusting `validate` to check assert CEL**: assert expressions that would fail every real teardown passed validation; Swamp validates structure, not CEL (@mgreten, [post](https://matgreten.dev/posts/trust-but-assert/)). Instead: run asserts against real data; write `expr` as raw CEL, never inside `${{ }}`.
- **`allowFailure: true` over a data contract**: it hid params arriving as the literal `"${{ aws_region }}"` and discovery outputs that did not match workflow inputs (@webframp, [gist](https://gist.github.com/webframp/dd9b7f899dd325d5708d398b8f1e90fc)). Instead: let contract errors fail; use `allowFailure` only for truly optional steps.
- **Endless adversarial review rounds**: after round 4, extra rounds add about as much uncertainty as they remove; 29% of issues never clean-passed (Watson Labs, reported, [blog](https://blog.watson-labs.co.uk/6-learnings-from-12000-agentic-code-reviews/)). Instead: cap rounds and allow ship-on-warn with a recorded reason.

### Lifecycles and state machines (`lifecycles-and-state-machines.md`)

- **Certifying every unit of a software factory**: receipts, contracts and a certifier per PR unit made a ~240-line PR take ~2 days and a 17-PR stack (~2,000 lines) take a week (@mgreten, reported, [post](https://matgreten.dev/posts/scaling-back-the-software-factory/)). Instead: aim for a reviewable draft; gate where a mistake is costly.
- **Slicing work into PRs before seeing the whole**: fixes landed in the wrong order in the stack (@mgreten, [post](https://matgreten.dev/posts/the-constraint-that-outlived-itself/)). Instead: prototype first, then split, with a tree-identity gate.

### API wrappers (`api-wrappers.md`)

- **Idempotency checked against local data**: after delete, `readResource` returns tombstoned data, so `create_or_update` PATCHed a resource that no longer existed and got 404; shipped in v0.8, fixed in v0.11 (@mfbaig35r, reported, [canonical.agency](https://canonical.agency/essays/what-four-hours-of-human-ai-engineering-actually-ships)). Instead: reconcile against the remote system.
- **Trusting a method's success**: a FreeIPA cert method returned success on a no-op ([thepotato.tech](https://thepotato.tech/posts/swamp-as-a-service/)); a base Tailscale type's zod schema stripped a field, sent an empty PATCH and reported success (`@sntxrr/tailscale-external-acl-management`). Instead: read back after every write.

### Hosts and devices (`hosts-and-devices.md`)

- **Wrapping the obvious host command**: `docker image prune` never touches build cache; 59.5 GB of a 77 GB reclaim was build cache (`@sntxrr/docker-reclaim`, reported). Instead: encode the expert path in the method.
- **Treating a broker acknowledgement as device state**: 7,625 MQTT errors before the author noticed a wrong broker (@mgreten, reported, [post](https://matgreten.dev/posts/the-robot-vacuum-needed-a-contract/)). Instead: record the action result apart from the observed device state.
- **Fighting a vendor's "approved" path**: "a full day or two" lost before driving the device over plain SSH and serial (@jpisgeek, reported, [post](https://blog.slogd.net/posts/eleven-fails-and-a-robot/)). Instead: start with the plainest transport.
- **Interactive first-run bootstrap under systemd restart**: `Restart=on-failure` kept requesting new device codes ([thepotato.tech](https://thepotato.tech/posts/swamp-as-a-service/)). Instead: bootstrap once by hand, then run the service.

### Discovery and drift (`discovery-and-drift.md`)

- **Reading an inventory diff at face value**: an S3 drift rate of 69% was a pagination artifact (@webframp, [post](https://webframp.com/posts/drift-detection-as-composition/)). Instead: check pagination before you trust a drift number; refuse to classify from a partial listing.

### Audits and reports (`audits-and-reports.md`)

- **A scanner that returns clean on what it did not search**: "Returning clean in that situation is worse than returning an error" (@mellens, [post](https://jei.beehiiv.com/p/prompts-in-software-out-efab09c8b08a1587)). Instead: report `unreachable`, `unknown` or "not checked" explicitly, as the `@swamp/cve/*` scanners do.

### Notify and webhooks (`notify-and-webhooks.md`)

- **A notifier that reports "nothing happened"**: every 10 minutes, with nothing to act on (@mgreten, [post](https://matgreten.dev/posts/capture-debt)). Instead: send only what needs judgment.
- **Webhooks over plain HTTP**: the manual warns against `@swamp/telegram` webhooks over plain HTTP ([manual](https://swamp-club.com/manual/how-to/set-up-webhooks)). Instead: TLS.

### Vault and datastore providers (`vault-and-datastore-providers.md`)

- **One large shared index over a slow uplink**: a ~95 MB monolithic index in a shared S3 datastore plus a global write lock wedged four processes, one for nearly ten hours (@mgreten, reported, [post](https://matgreten.dev/posts/swamp-fables/)). Instead: keep big shared datastores near their writers.
- **A datastore backend under swarm load**: each DynamoDB fix moved the ceiling (hot partition, lock contention, catalog metadata) at 500 Fargate workers (@webframp, reported, [post](https://webframp.com/posts/seven-months-with-swamp/)). Instead: load-test the backend you choose before you depend on it.

### Extending types (`extending-types.md`)

- **Collaborating on a shared extension across collectives**: unclear hosting and merging rights; "the shortcut is usually faster, making it partially broken" (@evrardjp, [tlaas.eu](https://www.tlaas.eu/blog/my-experience-with-swamp-extensions/)). Instead: add a method to the upstream type first; fork only to strip a concern upstream will not take, and record provenance.

### Swamp tooling (`swamp-tooling.md`)

- **Trusting a plugin manifest nobody checks**: an audit found 41 of 43 referenced paths dead and a skill silently overwritten with agent chatter (@mgreten, reported, [post](https://matgreten.dev/posts/swamp-fables/)). Instead: check manifests in CI.
- **Watching scheduled work only in aggregate**: one chatty workflow masks a dead one (`@magistr/swamp-watch` description). Instead: compare each declared schedule with its run history.

### Fuse and score, apps

No reported failures found as of the snapshot. Evidence on apps is thin in general.
