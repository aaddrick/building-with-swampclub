# Projects: Notifications, Outboxes and Webhooks

Snapshot 2026-12-20. Pull counts are from the registry on that date.

Community projects that use this shape, grouped by sub-type and sorted by pulls within a group. One line per extension, from its registry description. Numbers in a line are author-reported. Watchers that only emit on change usually sit under a data shape with this one as secondary; read the secondary list. The shape, sketch, variants and field lessons are in `notify-and-webhooks.md`.

**Chat and push senders**
- @magistr/telegram-send — Telegram Bot API send methods plus a serve webhook scheme that verifies Telegram's secret header. 656 pulls; 656 pulls: [registry](https://swamp-club.com/extensions/@magistr/telegram-send) · [source](https://github.com/umag/swamp-workspace)
- @mgreten/ntfy-notify — ntfy push sender, direct or via outbox transport contract. 418 pulls; 418 pulls: [registry](https://swamp-club.com/extensions/@mgreten/ntfy-notify) · [source](https://github.com/meagerfindings/mgreten-swamp-extensions)
- @keeb/discord — Posts messages to Discord via webhook from workflows; 395 pulls: [registry](https://swamp-club.com/extensions/@keeb/discord) · [source](https://github.com/keeb/swamp-discord)
- @mgreten/slack-blocks — Slack Block Kit messages with file uploads via external-upload flow; 259 pulls: [registry](https://swamp-club.com/extensions/@mgreten/slack-blocks) · [source](https://github.com/meagerfindings/mgreten-swamp-extensions)
- @bixu/slack — Sends Markdown messages to Slack channels via the Web API; 104 pulls: [registry](https://swamp-club.com/extensions/@bixu/slack) · [source](https://github.com/bixu/swamp-extensions)
- @sntxrr/apprise-notify — Apprise fan-out to many services; 83 pulls: [registry](https://swamp-club.com/extensions/@sntxrr/apprise-notify) · [source](https://github.com/sntxrr/swamp-apprise)
- @mgreten/macos-say-tts — Speaks text via macOS say as a notification channel; 63 pulls: [registry](https://swamp-club.com/extensions/@mgreten/macos-say-tts) · [source](https://github.com/meagerfindings/mgreten-swamp-extensions)
- @dismal_swamper/pushover — Sends push notifications via Pushover; 39 pulls: [registry](https://swamp-club.com/extensions/@dismal_swamper/pushover) · [source](https://github.com/sam-atkins/pushover-ext)
- @reset/discord-webhook — Posts Discord webhook embeds; 11 pulls: [registry](https://swamp-club.com/extensions/@reset/discord-webhook)
- @mimor/gotify — Gotify send, list, delete messages; 4 pulls: [registry](https://swamp-club.com/extensions/@mimor/gotify) · [source](https://github.com/mimor/swamp-gotify)

**Email and SMS**
- @keeb/twilio — Sends SMS/MMS and manages Twilio numbers; 50 pulls: [registry](https://swamp-club.com/extensions/@keeb/twilio) · [source](https://github.com/keeb/swamp-twilio)
- @keeb/resend — Resend email API with templates; 43 pulls: [registry](https://swamp-club.com/extensions/@keeb/resend) · [source](https://github.com/keeb/swamp-resend)
- @keeb/mailgun — Mailgun email delivery; 35 pulls: [registry](https://swamp-club.com/extensions/@keeb/mailgun)

**Outboxes, dedupe ledgers and announce-once**
- @mgreten/notification-outbox — Transport-neutral secret-redacting outbox: enqueue deduped records, drain via supplied transport; 216 pulls: [registry](https://swamp-club.com/extensions/@mgreten/notification-outbox) · [source](https://github.com/meagerfindings/mgreten-swamp-extensions)
- @mgreten/notification-outbox-workflows — Workflow patterns for enqueue, scoped dispatch and drain of outbox records; 46 pulls: [registry](https://swamp-club.com/extensions/@mgreten/notification-outbox-workflows) · [source](https://github.com/meagerfindings/mgreten-swamp-extensions)
- @aaronge/news-w-anchor — Posts one unseen satire article per day to Discord, keeping a ledger resource to dedupe; 38 pulls: [registry](https://swamp-club.com/extensions/@aaronge/news-w-anchor) · [source](https://github.com/aaron-dernley/news-w-anchor)
- @keeb/luma — Polls Luma guest lists for net-new sign-ups, announces each once; first run seeds silently; 17 pulls: [registry](https://swamp-club.com/extensions/@keeb/luma) · [source](https://github.com/keeb/swamp-luma)

**Composed reports and pages to humans**
- @magistr/distress — Agent distress beacon: any agent, including background ones, pages a human through a method; 44 pulls: [registry](https://swamp-club.com/extensions/@magistr/distress) · [source](https://github.com/umag/swamp-workspace)
- @lint/discord-notifier — Weekly Discord report composing embeds and CSVs from other @lint behaviors' data; 39 pulls: [registry](https://swamp-club.com/extensions/@lint/discord-notifier) · [source](https://github.com/sock-lint/swamp-extensions)

**Metrics push**
- @sntxrr/prometheus-pushgateway — Pushes metrics from scheduled methods into Prometheus Pushgateway; 72 pulls: [registry](https://swamp-club.com/extensions/@sntxrr/prometheus-pushgateway) · [source](https://github.com/sntxrr/swamp-prometheus)

**Inbound webhooks**
- @evrardjp/opencode-session-archive — Ingests OpenCode session metadata via webhook into archived data with an overview report; 32 pulls: [registry](https://swamp-club.com/extensions/@evrardjp/opencode-session-archive) · [source](https://github.com/evrardjp/swamp-extensions)
- @svendowideit/linkdrop — Webhook receives shared URLs into a durable SQLite inbox; 31 pulls: [registry](https://swamp-club.com/extensions/@svendowideit/linkdrop) · [source](https://github.com/SvenDowideit/swamp-linkdrop)
- @twonines/coder-event-log — Records Coder webhook payloads with receipt metadata; 30 pulls: [registry](https://swamp-club.com/extensions/@twonines/coder-event-log) · [source](https://codeberg.org/twonines/swamp-extensions)
- @owonwo/figma-webhook — Verifies Figma webhook passcode, queues a run only for root @agent comments; 9 pulls: [registry](https://swamp-club.com/extensions/@owonwo/figma-webhook) · [source](https://github.com/owonwo/swamp-workspaces)
- @bmonty/slack-commands — Webhook extension verifies Slack slash-command signatures, allow-lists users/channels, then starts swamp workflows; 7 pulls: [registry](https://swamp-club.com/extensions/@bmonty/slack-commands) · [source](https://github.com/bmontgomery/swamp-slack-commands)

**Also seen as a secondary shape**
- [@aaronge/secret-santa](https://swamp-club.com/extensions/@aaronge/secret-santa), [@bixu/tailnet-healthcheck](https://swamp-club.com/extensions/@bixu/tailnet-healthcheck), [@club_aqua_back_deck/sentry-telemetry](https://swamp-club.com/extensions/@club_aqua_back_deck/sentry-telemetry), [@figy/glkvm-health](https://swamp-club.com/extensions/@figy/glkvm-health), [@gklijs/beeper](https://swamp-club.com/extensions/@gklijs/beeper), [@gklijs/linkedin](https://swamp-club.com/extensions/@gklijs/linkedin), [@josh/t3code](https://swamp-club.com/extensions/@josh/t3code), [@magistr/anilist](https://swamp-club.com/extensions/@magistr/anilist), [@magistr/funda-search](https://swamp-club.com/extensions/@magistr/funda-search), [@magistr/yandex-mail](https://swamp-club.com/extensions/@magistr/yandex-mail), [@mgreten/civilian-disruption](https://swamp-club.com/extensions/@mgreten/civilian-disruption), [@mgreten/github-pr-feed](https://swamp-club.com/extensions/@mgreten/github-pr-feed), [@mgreten/local-safety-watch](https://swamp-club.com/extensions/@mgreten/local-safety-watch), [@mgreten/observability-workflows](https://swamp-club.com/extensions/@mgreten/observability-workflows), [@mgreten/pr-watcher](https://swamp-club.com/extensions/@mgreten/pr-watcher), [@mgreten/road-trip-risk-watch](https://swamp-club.com/extensions/@mgreten/road-trip-risk-watch), [@mgreten/service-watchdog](https://swamp-club.com/extensions/@mgreten/service-watchdog), [@mgreten/todoist-watcher](https://swamp-club.com/extensions/@mgreten/todoist-watcher), [@mgreten/unifi-cve-watcher](https://swamp-club.com/extensions/@mgreten/unifi-cve-watcher), [@owonwo/community-pipeline](https://swamp-club.com/extensions/@owonwo/community-pipeline), [@owonwo/serve-gate](https://swamp-club.com/extensions/@owonwo/serve-gate), [@puddleworks/serve-token-expiry](https://swamp-club.com/extensions/@puddleworks/serve-token-expiry), [@svendowideit/host-metrics](https://swamp-club.com/extensions/@svendowideit/host-metrics), [@svendowideit/nanokvm](https://swamp-club.com/extensions/@svendowideit/nanokvm)
