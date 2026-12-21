# Shape: Notifications, Outboxes and Webhooks

Snapshot 2026-12-20. Pull counts and scores are from the registry on that date. Pulls include automatic dependency and auto-resolve fetches, so they measure use by other repos, CI and serve, not merit.

**Use when** Swamp must talk to people or be talked to: post a result to Slack, Discord, Telegram, ntfy or email; page a human when an agent is stuck; send a weekly digest; announce each new sign-up once; start a workflow from a GitHub, Linear, Figma, Coder or Slack slash-command event.

## The shape

```
outbound:  data from other behaviors → decide "is this new or changed?" (watermark, fingerprint, ledger)
           → enqueue a deduped, redacted record (outbox) → transport behavior sends → record delivered/failed
inbound:   provider POST → swamp serve route (/hooks/...) → scheme verifies signature (fail closed, 401)
           → optional transform + respond (reply now, decide enqueue) → trigger.inputs maps webhook.body
           → workflow runs as service:webhook → steps read inputs.*, never webhook.*
```

For a signature check alone, use the built-in `scheme: slack` (HMAC-SHA256 over `X-Slack-Signature`; [manual](https://swamp-club.com/manual/reference/swamp-serve/webhooks#slack)). Write an extension scheme only when you need what `respond`/`enqueue` give: allow-lists, an immediate reply, or dropping events.

Real code, trimmed from `@bmonty/slack-commands` ([source](https://github.com/bmontgomery/swamp-slack-commands)): a webhook extension that verifies Slack's signature, allow-lists callers and answers within Slack's 3-second limit.

```ts
// extensions/webhooks/slack_command.ts
export const webhook = {
  type: "@bmonty/slack-command",
  name: "Slack slash command",
  description: "Verifies Slack slash command requests, parses them, allow-lists users per subcommand, and replies within Slack's 3-second limit",
  configSchema: ConfigSchema,                     // subcommands: { <name>: { allowedUsers?, allowedChannels?, ack? } }
  createHandler: (rawConfig: Record<string, unknown>) => {
    const config = ConfigSchema.parse(rawConfig);
    return {
      signatureHeader: "x-slack-signature",
      requiredHeaders: ["x-slack-signature", "x-slack-request-timestamp"],
      // HMAC over `v0:<timestamp>:<body>`, constant-time compare, rejects timestamps older than 300 s
      verify: (body: Uint8Array, headers: Headers, secret: string) => verifySlackSignature(body, headers, secret),
      transform: (body: unknown) => parseCommand(body),   // form body → { subcommand, args, userId, channelId, ... }
      respond: (payload: { body: unknown }) => {
        const cmd = payload.body as SlashCommand;
        if (cmd.sslCheck) return { status: 200, enqueue: false };
        const d = decide(cmd, config);                   // unknown or not allowed → ephemeral reply, enqueue: false
        return { status: 200, headers: { "Content-Type": "application/json" },
                 body: { response_type: d.responseType, text: d.text }, enqueue: d.enqueue };
      },
    };
  },
};
```

```yaml
# serve.yaml (from the extension README)
webhooks:
  - route: /hooks/slack/deploy
    workflow: slack-deploy
    secret: "@file=/etc/swamp/slack-signing-secret"
    scheme: "@bmonty/slack-command"
    config:
      subcommands:
        test: { description: Deploy main to test }
        production: { description: Deploy to production, allowedUsers: [U0123ABCD], allowedChannels: [C0123ABCD] }
```

```yaml
# the workflow's trigger maps the verified payload to inputs
trigger:
  inputs:
    environment: ${{ webhook.body.subcommand }}
    requestedBy: ${{ webhook.body.userId }}
```

Built-in schemes (`github`, `linear`, `stripe`, `slack`, `jira`, `generic`), secret sources and route files are in `../building-with-swampclub/reference/serve-and-remote.md`; `trigger.inputs` rules are in `../building-with-swampclub/reference/workflows.md`; the `webhook` export is in `../building-with-swampclub/reference/extensions.md`.

## Variants

- **Chat and push sender.** One behavior per channel with a `send` method and the token as a sensitive global argument from a vault (`@magistr/telegram-send`, `@mgreten/slack-blocks`, `@keeb/discord`, `@mgreten/ntfy-notify`, `@dismal_swamper/pushover`, `@mimor/gotify`). `@sntxrr/apprise-notify` fans out to many services through one gateway.
- **Sender plus inbound scheme in one package.** `@magistr/telegram-send` ships `models` and `webhooks`: send methods plus a `@magistr/telegram-webhook` scheme that checks Telegram's secret header in constant time. The official `@swamp/telegram` scheme does the same; the manual says use it only over HTTPS.
- **Transport-neutral outbox.** Enqueue a deduplicated, redacted record; drain it through a caller-supplied transport; the outbox owns dedupe and retry state and gives at-least-once delivery (`@mgreten/notification-outbox` + `@mgreten/notification-outbox-workflows`). The dispatcher reads only records from one exact enqueue step, never the global pending queue.
- **Announce once, seed silently.** A ledger resource of what was already posted; the first run records everything and posts nothing (`@keeb/luma` sign-ups, `@aaronge/news-w-anchor`).
- **Emit only on change.** Watermarks, fingerprints and transition-only alerts so nothing repeats (`@mgreten/github-pr-feed` per-PR watermark, `@mgreten/road-trip-risk-watch`, `@mgreten/unifi-cve-watcher` new CVEs only, `@mgreten/service-watchdog` transitions with no delivery capability of its own).
- **Composed report to chat.** A notifier reads other behaviors' data and builds embeds and CSVs weekly (`@lint/discord-notifier`).
- **Agent-to-human paging.** Any agent, including a background one, calls one method to page a human (`@magistr/distress`).
- **Inbound inbox.** Webhook payload lands as durable data with receipt metadata (`@svendowideit/linkdrop` into SQLite, `@twonines/coder-event-log`, `@evrardjp/opencode-session-archive`).
- **Filter before queuing.** `respond` returns `enqueue: false` for events you do not want (`@owonwo/figma-webhook` queues only root `@agent` comments; `@bmonty/slack-commands` drops unknown subcommands and callers not on the allow-list).
- **Metrics push.** Scheduled methods push gauges to Prometheus Pushgateway (`@sntxrr/prometheus-pushgateway`); `@club_aqua_back_deck/sentry-telemetry` sends Swamp's own traces to Sentry.

## Field lessons

- Verification is fail-closed: a `false` return or a throw from `verify` answers 401, and hooks never fire. There is no handler timeout, so keep `verify`, `transform` and `respond` fast. Manual: [extension webhook schemes](https://swamp-club.com/manual/reference/swamp-serve/webhooks#handler-lifecycle).
- A static header secret (Telegram) is weaker than an HMAC; serve it only over HTTPS. Manual: [set up webhooks](https://swamp-club.com/manual/how-to/set-up-webhooks).
- Expose only the webhook route, never serve's API or dashboard. @bmonty documents Cloudflare Tunnel and ngrok policies that 404 every other path; an unsigned request returning 401 is a quick external check. [README](https://github.com/bmontgomery/swamp-slack-commands)
- Map `webhook.*` only in `trigger.inputs`; a step that reads `webhook` fails with `Unknown variable: webhook`. Payloads are inert data. Pair a webhook with a cron sweep to catch missed deliveries. See `../building-with-swampclub/reference/serve-and-remote.md`.
- Bound webhook runs per workflow with `vaults:`, not with a grant to `service:webhook`, which applies to every webhook run on the server. Manual: [limit run vault access](https://swamp-club.com/manual/how-to/swamp-serve/limit-run-vault-access#bound-scheduled-and-webhook-runs).
- Inbound alert → `swamp serve` → triage workflow → exactly one outcome (incident, dismissal, resolution); page a human if any part fails. Watson Labs on Swamp Club's own alert triage; the post also promotes TypeSafe AI screening. [write-up](https://blog.watson-labs.co.uk/typesafe-ai-alert-fatigue/)
- Ask what happens when the next batch is ten times bigger before an agent posts to humans. An agent learning from small runs tagged a whole SDR team. @tituscapilnean. [write-up](https://tituscapilnean.ro/posts/agent-tagged-the-whole-sdr-team/) Put approval before steps that notify many people (`gates-and-approvals.md`).
- Send only what needs judgment. A notifier that says "nothing happened" every 10 minutes is noise. @mgreten. [write-up](https://matgreten.dev/posts/capture-debt)
- Record an acknowledgement so the system knows a report was received. @mgreten. [write-up](https://matgreten.dev/posts/the-update-button-needed-a-second-opinion/)
- Treat delivery as at-least-once and pass an idempotency key to transports that support one. `@mgreten/notification-outbox-workflows` derives `payload` and `idempotencyKey` per notification so a fan-out cannot reuse another record's key. [README](https://github.com/meagerfindings/mgreten-swamp-extensions/tree/main/packages/notification-outbox-workflows)
- Echo caller text as plain text so it cannot smuggle mentions such as `<!channel>`. `@bmonty/slack-commands` escapes `<` and `>` in the acknowledgement.
- Route sensitive sender arguments to a vault; `@magistr/telegram-send` marks `botToken` and `webhookSecret` sensitive. See `../building-with-swampclub/reference/vaults.md`.

## Flagships

**@magistr/telegram-send** ([registry](https://swamp-club.com/extensions/@magistr/telegram-send), [source](https://github.com/umag/swamp-workspace), 656 pulls). Read it for one package that both sends and receives. Send methods for text, photos, documents, video and rich messages, `getMe` as a smoke test, webhook registration methods, and a serve scheme that verifies Telegram's secret header in constant time and exposes flat `callback`, `document` and `magnet` views to workflows.

**@mgreten/notification-outbox + -workflows** ([registry](https://swamp-club.com/extensions/@mgreten/notification-outbox), [source](https://github.com/meagerfindings/mgreten-swamp-extensions), 216 and 46 pulls). A transport-neutral, secret-redacting outbox and three workflows: send one, dispatch the records one enqueue step produced (concurrency one), and deliver a thin watchdog alert. A dedupe hit emits nothing, so there is nothing to dispatch. Read it before you build any notifier that might repeat itself. Its behavior export is type-annotated, so the registry does not list it as a behavior; write `export const model = {...} satisfies ...` instead ([publishing](https://swamp-club.com/manual/reference/extensions/publishing#behavior-catalog)).

**@bmonty/slack-commands** ([registry](https://swamp-club.com/extensions/@bmonty/slack-commands), [source](https://github.com/bmontgomery/swamp-slack-commands), 7 pulls). A webhooks-only extension and the sketch above: signature and replay check, per-subcommand allow-lists, an immediate reply, and `enqueue` only for accepted commands. Low pulls, but the clearest inbound example, with tests and exposure guidance.

Full list: `projects/notify-and-webhooks.md`.

Related shapes: `gates-and-approvals.md` (approval before mass notification, chat-button approval), `fuse-and-score.md` (watchers that decide what is worth sending), `audits-and-reports.md` (the reports being sent), `agents-in-workflows.md` (webhook-started triage).
