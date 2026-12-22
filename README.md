<p align="center">
  <strong>Building with Swamp</strong><br>
  <em>Design judgment and community prior art for Swamp automations, for your coding agent.</em><br>
  <em>Behaviors, workflows, lifecycles, vaults, serve. 1,279 community extensions and 100 more repos, sorted by shape.</em>
</p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/github/license/aaddrick/building-with-swampclub?style=flat" alt="License"></a>
  <a href=".github/workflows/checks.yml"><img src="https://img.shields.io/github/actions/workflow/status/aaddrick/building-with-swampclub/checks.yml?label=checks&style=flat" alt="Checks"></a>
  <a href=".github/workflows/plugin-load-check.yml"><img src="https://img.shields.io/github/actions/workflow/status/aaddrick/building-with-swampclub/plugin-load-check.yml?label=plugin%20loads&style=flat" alt="Plugin loads"></a>
</p>

<p align="center">
  <a href="https://www.linkedin.com/in/aaddrick/">Connect on LinkedIn!</a>
</p>

> [!NOTE]
> This is an unofficial, community skill. It is not made, reviewed, or endorsed by Swamp Club, the company that makes Swamp. See [How this relates to the official Swamp skills](#how-this-relates-to-the-official-swamp-skills).

[Swamp](https://swamp-club.com) is an automation framework that AI agents operate. You describe what you want; the agent writes behavior definitions in YAML against typed TypeScript behavior types, wires them into workflows with CEL, keeps secrets in vaults, and every run leaves versioned data you can query. Work the agent would otherwise redo in its context window every time becomes code that runs the same way every time.

Swamp ships its own skills that teach an agent the CLI. These five skills do the step before: they help the agent decide **what** to build and show it **what others already built**. They install in Claude Code, Claude Desktop and claude.ai, Codex, Antigravity CLI, Cursor, Devin CLI, Factory Droid, GitHub Copilot CLI, Grok Build CLI, Hermes Agent, Kimi Code, OpenCode, Pi, Qwen Code, Muse, and Muse Code.

What the agent gets:

- **Four narrow skills that load on the problem, not the product.** `judging-swamp-fit` (should this cron job, script or routine move into Swamp at all?), `swamp-prior-art` (does it already exist before you write a type or wrap a CLI?), `wiring-swamp-workflows` (gate on output, two writers on one data name, approvals, retries, secrets, parallel steps) and `swamp-failure-modes` (a catalog of how Swamp designs break, by construct, for reviewing a workflow or plan). Each points back to the hub skill, `building-with-swampclub`, for the reference files and the prior-art library.

- **When Swamp fits and which primitive to use.** Behavior type or definition, workflow, extension, report, lifecycle, timer or trigger, scheduled workflow, app, vault, serve or worker, with 14 design rules drawn from the manual and from people who shipped.
- **A summary of the manual, by concept.** Eight reference files distilled from the 220-page [Swamp manual](https://swamp-club.com/manual), each with real YAML, TypeScript and CEL, the gotchas, and a "common mistakes" table. Snapshot 2026-12-20.
- **A prior-art library.** 1,279 of the registry's 1,413 community extensions, plus 100 public GitHub repos that never reached it, sorted into 13 implementation shapes. API wrappers are curated and grouped by the API they wrap. Each shape has a sketch, field lessons and flagship projects, and a list of approaches that did not work.

## Install

<details>
<summary><strong>Claude Code</strong></summary>

```bash
claude plugin marketplace add aaddrick/building-with-swampclub
```

```bash
claude plugin install building-with-swampclub@building-with-swampclub
```

The skill loads on its own when you work on Swamp designs. To load it by hand, type:

```
/building-with-swampclub:building-with-swampclub
```

</details>

<details>
<summary><strong>Claude Desktop, Cowork, and claude.ai</strong></summary>

**Step 1.** Open **Customize > Plugins**, select **Add**, then **Add marketplace**.

**Step 2.** Choose **Add from a repository**.

**Step 3.** Enter `aaddrick/building-with-swampclub` or the full GitHub URL, then select **Sync**. If the dialog shows **Sync automatically**, leave it on so the plugin updates when this repository does.

**Step 4.** Select **Add** next to **Building with Swamp**.

**Step 5.** The button changes to **Added**, and the listing shows the version. The plugin also appears in the desktop app and Cowork on the same account.

</details>

<details>
<summary><strong>Codex CLI and Codex app</strong></summary>

Add the marketplace and install the plugin:

```bash
codex plugin marketplace add aaddrick/building-with-swampclub
```

```bash
codex plugin add building-with-swampclub@building-with-swampclub
```

Check that it installed:

```bash
codex plugin list
```

The Codex app reads the same Codex config, so the plugin shows up there too. Open **Plugins** in the sidebar to see it.

Start a new thread. Codex loads the skill when the task matches. To load it by hand, type:

```
$building-with-swampclub:building-with-swampclub
```

</details>

<details>
<summary><strong>Antigravity CLI</strong></summary>

```bash
agy plugin install https://github.com/aaddrick/building-with-swampclub
```

Check that it installed:

```bash
agy plugin list
```

Start a new session. Antigravity CLI loads the skill when the task matches. To load it by hand, type:

```
/building-with-swampclub:building-with-swampclub
```

Coming from Gemini CLI? If `agy plugin import gemini` brought this extension over, run the install command above anyway so the current copy replaces the imported one.

</details>

<details>
<summary><strong>Cursor</strong></summary>

In Cursor Agent chat, type:

```
/add-plugin https://github.com/aaddrick/building-with-swampclub
```

Or open **Customize**, import a plugin **From GitHub Repository**, and enter `https://github.com/aaddrick/building-with-swampclub`. Then select **Install** next to **Building with Swamp** and choose project or user scope.

A plugin added from a GitHub URL can get stuck on an old commit. For dependable updates, clone the repository into Cursor's local plugin folder instead:

```bash
git clone https://github.com/aaddrick/building-with-swampclub.git ~/.cursor/plugins/local/building-with-swampclub
```

Then run **Developer: Reload Window**. Clone into that folder, don't symlink to it: Cursor skips symlinks that point outside it. To update, run `git pull` there and reload again.

Check that it installed: open **Customize**, then **Skills**. `building-with-swampclub` and the four narrow skills appear under **Agent Decides**.

Cursor loads the skill when the task matches. To load it by hand, type:

```
/building-with-swampclub
```

</details>

<details>
<summary><strong>Devin CLI</strong></summary>

Devin needs a signed-in account to manage plugins. If you are not signed in yet, run `devin auth login` first.

```bash
devin plugins install aaddrick/building-with-swampclub
```

Check that it installed:

```bash
devin plugins info building-with-swampclub
```

Start a new session. Devin loads the skill when the task matches. To load it by hand, type:

```
/building-with-swampclub:building-with-swampclub
```

To update it later:

```bash
devin plugins update building-with-swampclub
```

</details>

<details>
<summary><strong>Factory Droid</strong></summary>

```bash
droid plugin marketplace add https://github.com/aaddrick/building-with-swampclub
```

```bash
droid plugin install building-with-swampclub@building-with-swampclub
```

Check that it installed:

```bash
droid plugin list
```

In a Droid session, run `/skills` and open the Plugins tab to see the skill. Droid loads it when the task matches. To load it by hand, type `/building-with-swampclub` at the start of a prompt.

To update it later:

```bash
droid plugin marketplace update building-with-swampclub
droid plugin update building-with-swampclub@building-with-swampclub
```

</details>

<details>
<summary><strong>Gemini CLI (deprecated)</strong></summary>

Google is retiring Gemini CLI in favor of Antigravity CLI ([announcement](https://developers.googleblog.com/en/an-important-update-transitioning-gemini-cli-to-antigravity-cli/)). Use the Antigravity CLI steps above. The steps below remain for setups that still run Gemini CLI on a paid API key.

```bash
gemini extensions install https://github.com/aaddrick/building-with-swampclub
```

Check that it installed:

```bash
gemini extensions list
```

The output lists `building-with-swampclub` under **Agent skills**. Start a new session. Gemini CLI loads the skill when the task matches and asks you to approve it first. To load it by hand, ask Gemini to use the `building-with-swampclub` skill.

To update it later:

```bash
gemini extensions update building-with-swampclub
```

</details>

<details>
<summary><strong>GitHub Copilot CLI</strong></summary>

```bash
copilot plugin marketplace add aaddrick/building-with-swampclub
```

```bash
copilot plugin install building-with-swampclub@building-with-swampclub
```

Check that it installed:

```bash
copilot skill list
```

`building-with-swampclub` shows under "Plugin skills". Copilot loads it when the task matches. To load it by hand, ask Copilot to use the `building-with-swampclub` skill.

</details>

<details>
<summary><strong>Grok Build CLI</strong></summary>

```bash
grok plugin install aaddrick/building-with-swampclub --trust
```

Check that it installed:

```bash
grok inspect
```

`building-with-swampclub` appears under Skills. Start a new session. Grok loads the skill when the task matches. To load it by hand, type:

```
/building-with-swampclub
```

</details>

<details>
<summary><strong>Hermes Agent</strong></summary>

```bash
for s in building-with-swampclub judging-swamp-fit swamp-prior-art wiring-swamp-workflows swamp-failure-modes; do
  hermes skills install aaddrick/building-with-swampclub/skills/$s
done
```

Check that it installed:

```bash
hermes skills list
```

Start a new session. Hermes loads each skill when the task matches. To load the hub by hand, type:

```
/building-with-swampclub
```

You can install it as a plugin instead, with `hermes plugins install aaddrick/building-with-swampclub --enable`. A plugin skill does not load on its own, though: you have to ask Hermes to load the `building-with-swampclub` skill each time. The `skills install` route above does not have that limit.

</details>

<details>
<summary><strong>Kimi Code</strong></summary>

Inside Kimi Code, type:

```
/plugins install https://github.com/aaddrick/building-with-swampclub
```

Start a new session so the skill loads:

```
/new
```

Check that it installed. The plugin shows as enabled with no errors:

```
/plugins info building-with-swampclub
```

Kimi loads the skill when the task matches. To load it by hand, type:

```
/skill:building-with-swampclub
```

</details>

<details>
<summary><strong>OpenCode</strong></summary>

OpenCode loads skills from `~/.config/opencode/skills/` on its own. Clone this repository and link the five skill folders there:

```bash
git clone https://github.com/aaddrick/building-with-swampclub.git ~/.local/share/building-with-swampclub
mkdir -p ~/.config/opencode/skills
for s in ~/.local/share/building-with-swampclub/skills/*/; do
  ln -s "$s" ~/.config/opencode/skills/"$(basename "$s")"
done
```

On Windows, copy the folders instead of linking them.

Check that it installed:

```bash
opencode debug skill | grep '"name": "building-with-swampclub"'
```

Restart OpenCode. It loads each skill when the task matches. To load it by hand, ask it to use the skill tool to load `building-with-swampclub`.

To update, run `git -C ~/.local/share/building-with-swampclub pull`.

</details>

<details>
<summary><strong>Pi</strong></summary>

```bash
pi install https://github.com/aaddrick/building-with-swampclub
```

Check that it installed:

```bash
pi list
```

Start a new session. Pi loads the skill when the task matches. To load it by hand, type:

```
/skill:building-with-swampclub
```

</details>

<details>
<summary><strong>Qwen Code</strong></summary>

```bash
qwen extensions install https://github.com/aaddrick/building-with-swampclub:building-with-swampclub
```

The `:building-with-swampclub` suffix picks the plugin. Leave it off and Qwen asks you to pick one.

Check that it installed:

```bash
qwen extensions list
```

`building-with-swampclub` appears under `Skills:`. Restart Qwen Code. It loads the skill when the task matches. To load it by hand, type:

```
/building-with-swampclub:building-with-swampclub
```

To update it later:

```bash
qwen extensions update building-with-swampclub
```

</details>

<details>
<summary><strong>Muse (muse.ai)</strong></summary>

Muse loads skills from `~/workspace/skills/` on its own computer. Paste this command into a Muse chat and ask Muse to run it:

```bash
curl -fsSL https://raw.githubusercontent.com/aaddrick/building-with-swampclub/main/scripts/install_muse.sh | bash
```

The script copies the five skill folders there and rewrites each `SKILL.md` header into the shape Muse reads. Start a new chat. Muse loads the skill when the task matches. To update, run the command again.

</details>

<details>
<summary><strong>Muse Code</strong></summary>

Clone the repository:

```bash
git clone https://github.com/aaddrick/building-with-swampclub.git
```

Install the skills for every project:

```bash
for s in building-with-swampclub/skills/*/; do
  muse skills install "$s" --scope user
done
```

Check that it installed:

```bash
muse skills list
```

Start a new session. Muse Code loads the skill when the task matches. To load it by hand, type:

```
/building-with-swampclub
```

To install it as a plugin instead, turn on Muse Code's experimental plugins first. Plugins are off by default in Muse Code 1.4.2.

```bash
export MUSE_EXPERIMENTAL_PLUGINS=1
muse plugins marketplace add building-with-swampclub aaddrick/building-with-swampclub
muse plugins install building-with-swampclub@building-with-swampclub
```

</details>

<details>
<summary><strong>Any other agent that reads SKILL.md</strong></summary>

Copy the five folders under `skills/` into your agent's skills folder, side by side. Keep each folder whole: each `SKILL.md` links to the files beside it, and the skills link to each other's folders with `../<skill>/`.

</details>

## Use it with Swamp (optional, recommended)

The skill works without Swamp installed: the agent can design, review and search prior art from the files alone. To build and run what it designs, install Swamp and its official skills.

Install the CLI on macOS or Linux ([other systems](https://swamp-club.com/manual/how-to/install-swamp)):

```bash
curl -fsSL https://swamp-club.com/install.sh | sh
```

Then either let Swamp set everything up and hand a first task to your agent:

```bash
swamp start
```

or set up a repository yourself, which also installs the official `swamp` skills for your agent:

```bash
swamp repo init
```

`swamp update` keeps the binary and the official skills current. With both skills present, this one picks the design and the prior art, and hands off to the official `swamp` skill for every command and every error.

## What is inside

The skills load in layers, so the agent reads only what the task needs. Paths below the four narrow skills are inside `skills/building-with-swampclub/` (the hub) or `skills/swamp-prior-art/` (the library).

| File | What it holds | When the agent reads it |
|---|---|---|
| `judging-swamp-fit/SKILL.md` | Signals that a job belongs in Swamp, poor fits, splitting procedure from judgment, what it runs on | Deciding whether to move a job at all |
| `swamp-prior-art/SKILL.md` | Where prior art lives and what each search covers, common near misses, and the prior-art library | Before writing a type or wrapping a CLI |
| `wiring-swamp-workflows/SKILL.md` | What requests leave out (credentials, repeated side effects, data names, serve), and a symptom-to-primitive table | When steps depend on each other's data, approvals, retries or secrets |
| `swamp-failure-modes/SKILL.md` | How designs break, by construct: what gives it away, what breaks, the fix | When reviewing a workflow, type or plan |
| `SKILL.md` | When Swamp fits, which primitive to pick, 14 design rules, causes to check when something fails, common mistakes | Every Swamp design task |
| `reference/behaviors.md` | Behavior types and definitions, methods, schemas, resources, the `context` API, factory pattern, the model/behavior spelling | When it writes or reviews a behavior |
| `reference/extensions.md` | Extension layout and manifest, reports, apps, vault and datastore providers, publishing, trust, quality score, the registry | When it packages or publishes |
| `reference/workflows.md` | Jobs and steps, `forEach` and fan-out, `assert`, `manual_approval`, idempotency, retries, schedules, workflow guidance for agents | When it builds a workflow |
| `reference/data-and-cel.md` | The data layer, lifetimes and retention, `swamp data` queries, CEL functions, the audit timeline | When steps pass data or it queries history |
| `reference/lifecycles.md` | Lifecycles, transitions, timers and triggers, branching on stage, repair | When correctness depends on stage or time |
| `reference/vaults.md` | Vault providers, `vault.get`, sensitive fields, credential refresh, auditing reads | Whenever a secret is involved |
| `reference/serve-and-remote.md` | `swamp serve`, grants, webhooks, federation, workers and fleets, workspaces, giga-swamp | When something runs unattended or shared |
| `reference/repo-and-agents.md` | Install, `swamp start`, repo and datastore config, agent instruction files, doctor, telemetry | When it sets up or shares a repo |
| `swamp-prior-art/INDEX.md` | A map from "what I want to build" to a shape, plus one-line headlines of known bad fits | Before it designs something new |
| `swamp-prior-art/<shape>.md` | 13 shape files: a sketch, variants, field lessons, and two or three flagship projects | One or two per design |
| `swamp-prior-art/projects/<shape>.md` | The linked list for each shape, grouped by sub-type (by API for wrappers), with registry pull counts | When it needs more examples |
| `swamp-prior-art/projects/official.md` | The 1,049 official `@swamp` extensions in 34 families, mapped to shapes | Before it wraps an API or a host tool itself |
| `swamp-prior-art/projects/outside-registry.md` | Public repos with a Swamp repo or extension that the registry does not link | When the registry has no match |
| `swamp-prior-art/bad-fits.md` | What people tried that did not work, with the evidence | When a design looks like a known bad fit |
| `swamp-prior-art/more-indexes.md` | Blogs, talks, the podcast, community channels, and the GitHub search queries that find unlisted Swamp projects | When the library has no match |

## The prior-art library

Most catalogs sort projects by industry. This library sorts them by implementation shape. A Proxmox VM, a Steam release and a Pi-hole DNS record are all "wrap an API as typed behaviors"; sorted that way they share one sketch and one set of lessons. The 13 shapes:

- **[Wrap an API or CLI](skills/swamp-prior-art/api-wrappers.md)**: cloud, SaaS, git forges, DNS, self-hosted apps.
- **[Hosts and devices](skills/swamp-prior-art/hosts-and-devices.md)**: SSH fleets, Proxmox, Raspberry Pis, serial and USB hardware, homelab.
- **[Discovery and drift](skills/swamp-prior-art/discovery-and-drift.md)**: brownfield adoption, inventory sweeps, desired vs actual.
- **[Audits and reports](skills/swamp-prior-art/audits-and-reports.md)**: compliance checks, CVE hunts, metric samplers, briefings.
- **[Fuse and score](skills/swamp-prior-art/fuse-and-score.md)**: keep-scores, readiness rankings, cost planners.
- **[Gates and approvals](skills/swamp-prior-art/gates-and-approvals.md)**: dry-run then apply, approval by hash, evidence records.
- **[Lifecycles and state machines](skills/swamp-prior-art/lifecycles-and-state-machines.md)**: issue, cert and release lifecycles, timers and triggers.
- **[Agents in workflows](skills/swamp-prior-art/agents-in-workflows.md)**: coding-agent invokers, review panels, software factories.
- **[Notify and webhooks](skills/swamp-prior-art/notify-and-webhooks.md)**: chat, outboxes, inbound webhooks.
- **[Vault and datastore providers](skills/swamp-prior-art/vault-and-datastore-providers.md)**: 1Password, SOPS, HashiCorp Vault, DynamoDB and Postgres datastores.
- **[Extending types](skills/swamp-prior-art/extending-types.md)**: adding methods to official types, composition.
- **[Apps](skills/swamp-prior-art/apps.md)**: dashboards and UIs on serve.
- **[Swamp tooling](skills/swamp-prior-art/swamp-tooling.md)**: extension upkeep, run triage, skills packs.

The index also lists, one line each, the approaches that did not work. Evidence is thinner than it should be: as of the snapshot, every published write-up about Swamp comes from users, customers or staff, and no independent critical review exists yet. The file says so.

### Finding Swamp projects outside the registry

The registry holds only what authors publish. Many people keep whole automations, or extensions they never published, in public repos. Every initialized Swamp repo has a `.swamp.yaml` with a `swampVersion` key, so one code search finds them:

```bash
gh search code swampVersion --filename .swamp.yaml --limit 1000
```

On the snapshot date that query matched 233 repos. 100 of them have no registry entry that links them; they are listed in `skills/swamp-prior-art/projects/outside-registry.md`. The other queries that work, their precision, and how to rerun them without hitting GitHub's rate limit are in `skills/swamp-prior-art/more-indexes.md`.

## Does it help?

The harness that measures it is in [evals/](evals/README.md): real repos at the commit before an upstream fix, design and review tasks judged against a rubric, and a trigger suite, each run with the official Swamp skills alone and with this plugin added. The [eval report](evals/REPORT.md) has the results: a large gain on design and review tasks the skills cover, and no clear gain yet on held-out bugs.

## How this relates to the official Swamp skills

Swamp Club publishes its own agent skills, `swamp` and `swamp-getting-started`. They ship inside the Swamp binary: `swamp repo init` installs them for your coding agent, and `swamp update` keeps them current. The same skills are also packaged as a [Claude Code plugin](https://git.swamp-club.com/swamp-club/swamp-plugin). They are operational: a routing table sends the agent to a guide for each part of the CLI, and the guides say which command to run, with which flags, and what the output looks like. The skills have different names from this one and do not conflict, so install both. If you use the plugin, also run `swamp update`: on the snapshot date the plugin repository had not changed since July 2026 and still used the old "model" names, while the skills bundled with the binary track every release.

This skill does the step before that. It helps the agent decide what to build: a behavior, a workflow, an extension, a report, a lifecycle or a timer; whether Swamp is the right tool at all; and what the community already shipped. Its reference files summarize the manual by concept rather than copy the CLI. When the agent is ready to run a command, or something fails, the skill hands off to the official `swamp` skill and to `swamp help`.

Swamp changes almost daily. The skill is a snapshot of the [manual](https://swamp-club.com/manual), the [registry](https://swamp-club.com/extensions) and the community on 2026-12-20, and it tells the agent that the live manual wins on any conflict. If a fact is wrong, please open an issue with a link to the source.

## Credits

The facts about Swamp come from the [Swamp manual](https://swamp-club.com/manual) and Swamp Club's case studies, CVE pages, roadmap and podcast. The prior art comes from the authors who published extensions to the [registry](https://swamp-club.com/extensions), wrote up what they learned, or keep their Swamp repos public. Each shape file links the original projects and posts.

Swamp and Swamp Club are names of Swamp Club. This project uses them only to say what the skill is for.

## License

MIT. See [LICENSE](./LICENSE).
