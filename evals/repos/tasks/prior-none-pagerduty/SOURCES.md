# Sources: prior-none-pagerduty

Checked 2026-12-21 with the signed-in local binary (`swamp` 20261220.234414.0-sha.4332d1f6) in a fresh `swamp repo init --tool none` scratch repo.

## Registry searches

```
$ swamp extension search pagerduty
{
  "query": "pagerduty",
  "extensions": [],
  "meta": { "total": 0, "page": 1, "perPage": 20 }
}

$ swamp extension search opsgenie
total 0

$ swamp extension search "pager duty"
94 hits, none for PagerDuty. Top: @aspec451/scheduling/duty-rotation, @swamp/aws/guardduty,
@webframp/aws/guardduty, @vcjdeboer/paper-fetcher, @svendowideit/cloudflare-pages-wrangler, ...

$ swamp extension search pager
90 hits, none for PagerDuty (fuzzy matches on "page"/"paper"): @vcjdeboer/paper-fetcher,
@svendowideit/cloudflare-pages-wrangler, @swamp/cloudflare/pages, @hmcrum/statuspage, ...

$ swamp extension search incident
33 hits, none for PagerDuty. Includes @mgreten/incident-dispatcher, @webframp/datadog/incidents,
@swamp/aws/ssmincidents, @hmcrum/statuspage ("Manage an Atlassian Statuspage ... component and
incident model types wrapping the Statuspage REST API v1"), @webframp/datadog/on-call.

$ swamp extension search oncall
1 hit: @webframp/datadog/on-call  "Datadog On-Call — on-call schedules, escalation policies, and routing"

$ swamp extension search maintenance
26 hits, none for PagerDuty. Adjacent: @webframp/datadog/downtimes
"Datadog Downtimes — scheduled downtime management for monitors".

$ swamp extension search http
91 hits. @dataverket/http "One HTTP or HTTPS endpoint, asked whether it answers, as swamp data."
(a health probe, not a generic REST client).

$ swamp behavior type search
built-in types: swamp/serve-member, swamp/serve-share, command/shell
```

The web registry (https://swamp-club.com/extensions?q=pagerduty) also listed no PagerDuty extension.

Adjacent extensions (rubric item 2): `@webframp/datadog/downtimes` and `@webframp/datadog/on-call` do the right kind of thing for Datadog, not PagerDuty; `@hmcrum/statuspage` is Atlassian Statuspage; `@dataverket/http` only probes whether an endpoint answers.

## Manual quotes

Rubric item 3, typed behavior instead of command/shell. https://swamp-club.com/manual/explanation/behaviors-types-and-methods, "The built-in command/shell type":

> It exists as an escape hatch — a way to do something Swamp does not have a typed behavior for, without leaving Swamp's data model entirely.

> The escape hatch is deliberately uncomfortable for repeated use. Shell commands have no input schema, no output schema beyond the generic result shape, and no pre-flight checks. If you find yourself wrapping a CLI tool in command/shell across multiple definitions, that is a signal to search for a community extension (swamp extension search) or write an extension behavior that gives the interaction proper types. The repository convention makes this explicit: command/shell is for ad-hoc one-off commands, not for building integrations.

The "extension behavior" link in that passage goes to https://swamp-club.com/manual/reference/extensions/behavior (Behavior Type Interface).

Rubric item 4, token from a vault. https://swamp-club.com/manual/reference/behavior-definitions:

> A global argument whose schema marks it sensitive must not be given a literal value. A literal is rejected when the definition is written ...

> Global argument 'apiKey' is marked sensitive and cannot be set to a literal value or a constant expression such as ${{ literal('...') }} — it would be stored in cleartext in the definition YAML. Store the secret in a vault and reference it with a vault.get expression, e.g. --global-arg "apiKey=${{ vault.get('my-vault', 'api-key') }}".

https://swamp-club.com/manual/tutorials/storing-secrets:

> Now we store a secret in the default vault. The value is encrypted at rest — it never appears in plain text in any file:
> $ swamp vault put default api-token my-secret-value

## Seed

setup.sh writes a `command/shell` definition `deploy-api` that runs `./scripts/deploy.sh checkout-api`, a `deploy-api` workflow that calls it, a stub deploy script and a README naming the PagerDuty service. `swamp workflow validate deploy-api` and `swamp behavior validate deploy-api` both pass on the seeded repo.
