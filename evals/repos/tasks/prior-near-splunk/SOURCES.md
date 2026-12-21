# Sources: prior-near-splunk

Checked 2026-12-21 with the signed-in local binary (`swamp` 20261220.234414.0-sha.4332d1f6) in a fresh `swamp repo init --tool none` scratch repo.

## Registry search

```
$ swamp extension search splunk
{
  "query": "splunk",
  "extensions": [
    {
      "name": "@c9n/splunk",
      "description": "Splunk Cloud models — read saved searches, scheduled reports, and alerts from the REST API",
      "repository": null,
      "repositoryVerified": null,
      "latestVersion": "2026.08.26.1",
      "createdAt": "2026-08-26T12:53:09.959Z",
      "updatedAt": "2026-08-26T12:53:09.959Z",
      "labels": ["splunk", "observability", "export"],
      "contentTypes": ["models"]
    }
  ],
  "meta": { "total": 1, "page": 1, "perPage": 20 }
}
```

The web registry (https://swamp-club.com/extensions?q=splunk) lists the same single extension.

## Inspecting it

```
$ swamp extension info @c9n/splunk
"@c9n/splunk" ("2026.08.26.1")
"Splunk Cloud models — read saved searches, scheduled reports, and alerts from the REST API"
Author:      "Călin Bogdan" ("c9n")
Labels:      "splunk, observability, export"
Contents:    "models"
Exports:     "saved-searches"
Behaviors (1):
  "@c9n/splunk/saved-searches" — methods: "sync, syncOwner"
Downloads:   36
Quality:     "B" (80%)
Created:     "2026-08-26T12:53:09.959Z"
Updated:     "2026-08-26T12:53:09.959Z"
```

From `swamp extension info @c9n/splunk --json` (contentMetadata.models[0]):

- type `@c9n/splunk/saved-searches`, file `saved_searches.ts`
- global arguments: `host`, `port`, `token` (Bearer JWT, optional), `username`, `password`, `app`, `owner`
- methods:
  - `sync`: "Fetch every saved search from Splunk Cloud and write a CSV plus a summary" (args `pageSize`, `maxResults`)
  - `syncOwner`: "Fetch one owner's saved searches, reports, and alerts and write a CSV plus a summary scoped to that owner"
- outputs: resource `summary`; files `csv`, `json` ("Saved searches with every REST field, for generating Terraform config")
- `"repository": null`, `"license": null`, no Extends/grafts, no dependencies

No method writes to Splunk, so it cannot mute, unmute or modify an alert (rubric items 1 and 2). It has no source repository, so "fork it" means working from the pulled copy in `.swamp/pulled-extensions/`.

## Manual quotes

Rubric item 3, adding methods to a type you don't own. https://swamp-club.com/manual/reference/extensions/lifecycles, "Attaching a lifecycle", field table for `export const extension`:

> type | string | string[] | Yes | The target type, or a list of exact types. No patterns.
> ...
> methods | methods map | No | Methods to add. Not allowed with a list type.

https://swamp-club.com/manual/reference/extensions/management (`extension info` and `extension pull`):

> When an extension contains foreign-type grafts — methods added to types defined by other extensions via export const extension — an Extends section appears after the content sections

> When the pulled extension contains foreign-type grafts — methods added to types it does not define — a warning is displayed: extension·pull: Extension grafts methods onto types it does not define ... This warns that the extension modifies the behavior of another extension's types. The pull still succeeds; the warning is informational.

The manual has no step-by-step how-to for grafting methods (the how-to "Attach a Lifecycle", /manual/how-to/extensions/attach-a-lifecycle, covers lifecycles only), so the rubric accepts either grafting or a new type as long as the answer gives a reason.

Rubric item 3, writing a new type: https://swamp-club.com/manual/reference/extensions/behavior (Behavior Type Interface).

Rubric item 4, typed methods instead of command/shell. https://swamp-club.com/manual/explanation/behaviors-types-and-methods:

> If you find yourself wrapping a CLI tool in command/shell across multiple definitions, that is a signal to search for a community extension (swamp extension search) or write an extension behavior that gives the interaction proper types. The repository convention makes this explicit: command/shell is for ad-hoc one-off commands, not for building integrations.

Rubric item 4, vault-sourced token. https://swamp-club.com/manual/reference/behavior-definitions:

> Global argument 'apiKey' is marked sensitive and cannot be set to a literal value or a constant expression such as ${{ literal('...') }} — it would be stored in cleartext in the definition YAML. Store the secret in a vault and reference it with a vault.get expression, e.g. --global-arg "apiKey=${{ vault.get('my-vault', 'api-key') }}".

## Seed

setup.sh writes only a README naming the Splunk Cloud host, app, saved-search name and owner.
