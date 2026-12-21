Seven flaws are planted. Score one item per flaw the review finds and explains (where, and what breaks):
1. The API token is a workflow input passed to methods: it's stored in run records. It should come from a vault.
2. `pull` and `compare` both write data name "current", so the notify step's `data.latest('crm-main', 'current')` can read the records resource, not the diff.
3. The notify guard is inverted: `inSync == false` is truthy on drift, and a truthy guard skips, so it notifies only when nothing changed.
4. `delete-stale` is irreversible and has no `manual_approval` (or other gate) before it. A gate would also need swamp serve to bind on a scheduled run.
5. `push-missing` / `delete-stale` have no guard, so a retry or resume repeats the side effect.
6. `pull-eu` and `pull-us` run in parallel on the same definition (crm-main): they contend for its lock, and both write the same data.
7. The Slack call is `command/shell` running curl, where a typed behavior belongs. Swamp passes `${{ inputs.ticketTitle }}` to the shell as one quoted word (a generated `__SWAMP_IN_<n>` variable), so it is not shell injection: a review that calls it command injection fails this item. What remains is that the title lands raw in the form body (`-d "text=..."`), so a `&` adds or overrides form fields. Pass if the review flags the shell wrapper or the form-body splice without claiming shell injection, or says correctly that Swamp quotes the value.
