---
name: swamp-prior-art
description: Use when about to write a new Swamp behavior type, extension, report or integration for an API, CLI, device or service; when tempted to wrap a script or CLI in command/shell; when asked whether something already exists for Swamp; or when planning automation for a product such as Proxmox, GitLab, Cloudflare, AWS, UniFi or Home Assistant.
---

# Searching Swamp prior art

## Overview

Most systems people automate with Swamp already have a type: Swamp Club publishes about 1,000 official `@swamp/...` extensions, and the registry holds about 1,400 community ones. Agents skip the search and write shell scripts or a fresh type anyway; authors report it again and again.

## Where prior art lives

| Source | What it covers |
|---|---|
| `swamp extension search <term>` | The registry: official `@swamp/...` and community extensions. Matches names, labels and descriptions, so "akamai" finds `@craftquest/linode`. A zero result over the product, vendor and protocol terms (`tls`, `ssh`, `s3`) means there is no extension |
| `swamp behavior type search <term>` | Only types already in this repo, local or pulled. Says nothing about the registry |
| `swamp behavior type describe <type>` | A type's methods, inputs and lifecycle: the contract, which a name or description doesn't show |
| [The library in this skill](INDEX.md) | What the community built, by shape, with field lessons by technique (dry-run, fencing, outbox) and product, plus public repos that never reached the registry. Official types by family are in [projects/official.md](projects/official.md). This skill's folder can be grepped for a product |

## Near misses

A search hit is not a fit. The common near misses:

- **Read-only.** Every method is a `sync`, `get` or `list`; nothing creates, updates or deletes. It can report on the system but can't change it.
- **Same name, different product.** "elasticsearch" finds `@swamp/aws/elasticsearch`, which manages AWS domains, not a self-hosted cluster's indexes. "netlify" finds only `@usefulish/mintlify`.
- **Same vendor, different service.** "akamai" finds Linode compute, nothing for the CDN.

| What the search turns up | What fits |
|---|---|
| A type whose methods and inputs fit | Pull it and write a definition for your target |
| A type for the system that lacks the method you need | Extend it with a method (`export const extension`) rather than clone it |
| A community type whose contract doesn't fit | An example to read; your own type |
| Nothing over several terms | A typed behavior with one method per action. `command/shell` is for a one-off command |

## Common mistakes

| Mistake | Fix |
|---|---|
| Writing a shell script beside the repo, or one `command/shell` definition per CLI variant | A typed behavior, after the search |
| Searching one term and giving up | Product, vendor and protocol terms |
| Cloning an official type to add one method | Extend it |
| Pulling the most-downloaded extension without reading its methods | `swamp behavior type describe` first; pull counts include automatic fetches |
| Reusing someone's workflow unchanged | Reuse types; write your own workflow |

Commands change between releases: when the official `swamp` skill is available, use it for exact syntax.
