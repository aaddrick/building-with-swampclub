# realbug-b2-key-sync

- Repo: https://github.com/sntxrr/swamp-backblaze
- BASE (pre-fix): https://github.com/sntxrr/swamp-backblaze/tree/53760ec8bf02263cc6795568ad3af241d19feeca
- FIX: https://github.com/sntxrr/swamp-backblaze/commit/22187e5faace4a22bcacff381af1392aeb013701

## Commit message (relevant part)

> Stop sync and delete erasing where a key's secret was stored
>
> [...] `create` recorded secretDelivered: true and
> secretDestination: op://vault/item/applicationKey. A routine, read-only `sync`
> then overwrote both with false and null. Since data.latest() returns the newest
> snapshot, syncing a key made a delivered key look undelivered and destroyed the
> only durable pointer to the stored credential. `delete` did the same, at exactly
> the moment the pointer matters most: revoking the B2 key does not remove the
> 1Password item, so that item is now orphaned and, without the destination, hard
> to find.
>
> The schema said "True when this run wrote the secret", so the field was
> literally accurate — but it mixed run-scoped and key-scoped facts in one
> snapshot where every other field (capabilities, bucketIds, expirationTimestamp)
> describes the key. That is the actual design error.
>
> Both fields are now key-scoped and carried forward by sync and delete via
> context.readResource. Neither method observes delivery — B2 cannot tell you
> where a secret was filed — so neither may assert anything about it. [...]

## Fix diff (trimmed)

```diff
--- a/extensions/models/b2-key/b2_key.ts
+++ b/extensions/models/b2-key/b2_key.ts
   secretDelivered: z.boolean().describe(
-    "True when this run wrote the one-shot secret to 1Password Connect.",
+    "True when this key's one-shot secret was delivered to 1Password Connect. " +
+      "A property of the KEY, not of the run: sync and delete carry the value " +
+      "forward rather than resetting it, because neither observes delivery.",
   ),
+export async function loadPriorDelivery(context, keyId) {
+  const none = { secretDelivered: false, secretDestination: null };
+  if (!context.readResource) return none;
+  try {
+    const prior = await context.readResource(keyId);
+    if (!prior) return none;
+    return {
+      secretDelivered: prior.secretDelivered === true,
+      secretDestination: typeof prior.secretDestination === "string"
+        ? prior.secretDestination : null,
+    };
+  } catch { return none; }
+}
@@ sync
+        const priorDelivery = await loadPriorDelivery(context, keyId);
         const handle = await context.writeResource("key", keyId,
           toKeyResource(found ?? {}, {
             status: found ? "present" : "absent",
-            secretDelivered: false,
-            secretDestination: null,
+            secretDelivered: priorDelivery.secretDelivered,
+            secretDestination: priorDelivery.secretDestination,
@@ delete
+        const priorDelivery = await loadPriorDelivery(context, keyId);
         const handle = await context.writeResource("key", keyId,
           toKeyResource(deleted, {
             status: "absent",
-            secretDelivered: false,
-            secretDestination: null,
+            secretDelivered: priorDelivery.secretDelivered,
+            secretDestination: priorDelivery.secretDestination,
```

## Why it is visible at BASE

`extensions/models/b2-key/b2_key.ts` at BASE:
- `create` writes `key/<keyId>` with `secretDelivered: true, secretDestination: destinationRef` (line ~1137).
- `sync` (line ~973) and `delete` (line ~1209) write the same spec and instance name, `key/<keyId>`, with `secretDelivered: false, secretDestination: null` literals.
- The README (line ~28) tells users `secretDestination` on the snapshot records where the secret went. Swamp keeps versions per instance name and `data.latest()` reads the newest, so after any sync the pointer is gone. Everything is in one file; no runtime state needed.

## Checks

- BASE has the literals in both `sync` and `delete`; FIX replaces them with `loadPriorDelivery`.
- Behavior-type bug; `swamp workflow validate` does not look at it (the repo's one workflow is unrelated).
- No STRIP needed: CLAUDE.md is the swamp managed section only; reviews/ JSON mention `secretDelivered` only in a test-mutation note.
