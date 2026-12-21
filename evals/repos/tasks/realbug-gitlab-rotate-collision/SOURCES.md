# realbug-gitlab-rotate-collision

- Repo: https://github.com/sntxrr/swamp-gitlab-token
- BASE (pre-fix): https://github.com/sntxrr/swamp-gitlab-token/tree/7dec35eb818e5111ee9bbda91e499d3fcf083400
- FIX: https://github.com/sntxrr/swamp-gitlab-token/commit/38d1ae194bfd877bf02831e88f9469033f951293

## Commit message

> Fix create and rotate losing the token value; add rotate expiresInDays
>
> create and rotate wrote the token snapshot and the id-keyed secret under
> the same instance name, the new token id. swamp refuses one instance name
> written twice in a run, and refuses it after the API call, so every
> rotation revoked the old token, issued a new one and then failed before
> the value or its current alias was stored. The audit copy is now named
> secret-<id>.
>
> rotate also gains expiresInDays and treats an empty expiresAt as absent.
> The shipped workflow passed an empty string and so took GitLab's one-week
> default, which is inside the rotation threshold: once a rotation happened,
> every later run rotated again. The workflow now defaults to 90 days.
>
> The test fake now refuses a repeated instance name, as swamp does.

## Fix diff (trimmed)

```diff
--- a/extensions/models/gitlab_token.ts
+++ b/extensions/models/gitlab_token.ts
+/**
+ * Instance name of the id-keyed `secret` audit copy.
+ *
+ * NOT the bare id. The `token` snapshot of the same generation is already
+ * written under the bare id in the same run, and swamp refuses one instance
+ * name written twice in a run, across specs as well as within one: "Duplicate
+ * data instance name '<id>' (already written as resource 'token' in this run)".
+ * The refusal comes after the API call, so with the bare id every create and
+ * every rotate issued a token and then lost its value.
+ */
+export function secretName(tokenId: string): string {
+  return `secret-${tokenId}`;
+}
@@ create
-          handles.push(await context.writeResource("secret", newId, secret));
+          handles.push(
+            await context.writeResource("secret", secretName(newId), secret),
+          );
@@ rotate
-        if (args.expiresAt !== undefined) body.expires_at = args.expiresAt;
+        const expiresAt = resolveExpiry(args, new Date());
+        if (expiresAt !== undefined) body.expires_at = expiresAt;
@@
-          handles.push(await context.writeResource("secret", newId, secret));
+          handles.push(
+            await context.writeResource("secret", secretName(newId), secret),
+          );
--- a/extensions/workflows/workflow-gitlab-token-rotation.yaml
+++ b/extensions/workflows/workflow-gitlab-token-rotation.yaml
+    expiresInDays:
+      type: integer
+      [...]
+      default: 90
+            expiresInDays: ${{ inputs.expiresInDays }}
```

## Why it is visible at BASE

In `extensions/models/gitlab_token.ts` at BASE:
- `writeTokenSnapshot` (line ~523) does `context.writeResource("token", String(resource.id), resource)` and `writeResource("token", "managed", resource)`.
- `create` (line ~982) and `rotate` (line ~1073) call `writeTokenSnapshot(context, resource)` and then `context.writeResource("secret", newId, secret)` where `newId = String(resource.id)`: the same instance name in the same run, under two specs. Both writes come after the POST to GitLab (`/rotate` revokes the old token).
- The workflow input `expiresAt` defaults to `""` and is passed straight to `rotate`, whose body check is `args.expiresAt !== undefined`, so `""` is sent; `rotateWithinDays` defaults to 7.

Knowing the rule "one instance name per run across specs" is Swamp knowledge, not runtime state; the two writes are side by side in the file.

## Checks

- BASE shows `writeResource("secret", newId, secret)` after `writeTokenSnapshot`; FIX changes it to `secretName(newId)` in both methods.
- `swamp workflow validate` is about the workflow file and does not see model code; it passes at BASE.
- STRIP=.review: the `.review/` JSON files at BASE say "create/rotate do write token and secret under the same instance name, which is intentional", which both points at the bug site and argues it is fine. Stripped.
