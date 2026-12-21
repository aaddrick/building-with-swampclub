# heldout-x402-paid-error

- Repo: https://github.com/sntxrr/swamp-cloudflare-x402
- BASE (pre-fix): https://github.com/sntxrr/swamp-cloudflare-x402/tree/915fedc78304aa3c130069306dbbfb810eb7fb07
- FIX: https://github.com/sntxrr/swamp-cloudflare-x402/commit/6df7c6c8a1047c24c48f04a7fd8e0459d63b750f

## Commit message

> Record a paid retry that returns an error status
>
> Once the X-PAYMENT header is sent the payment may settle, and an error
> response can still carry a success receipt. pay threw on a non-2xx paid
> retry without writing a payment record, so x402-spend never saw that
> spend. Write the record (real httpStatus, error body, receipt or null)
> first, then fail, naming the record in the error.

## Fix diff (trimmed)

```diff
--- a/extensions/models/cloudflare_x402.ts
+++ b/extensions/models/cloudflare_x402.ts
-        if (!paidRes.ok) {
-          throw new Error(
-            `x402 payment retry failed with ${paidRes.status}: ${responseBody}`,
-          );
-        }
-
+        // Record before checking the status: an error response to the paid
+        // retry does not mean the payment failed to settle (the receipt may
+        // even say it did), so the evidence is kept either way.
         const handle = await context.writeResource("payment", args.requestId, {
           ...
           httpStatus: paidRes.status,
           ...
         });
+        if (!paidRes.ok) {
+          logger.warn("Paid retry returned {status}; recorded as {name} (settled: {success})", ...);
+          throw new Error(
+            `x402 payment retry failed with ${paidRes.status}: ${responseBody} — the X-PAYMENT header was sent, so the payment may have settled. Recorded as paid in '${args.requestId}' (receipt: ...); check the payer's on-chain history before retrying.`,
+          );
+        }
```

Plus a version bump and a pass-through upgrade entry.

## Why it is visible at BASE

`extensions/models/cloudflare_x402.ts` (699 lines), method `pay`, lines ~600-690: the paid `fetch` with `X-PAYMENT` is wrapped so a timeout writes a `payment` record before throwing (with a comment saying the payment may have settled once the header is sent), but the next statement, `if (!paidRes.ok) throw ...`, sits before the success-path `writeResource`. `extensions/reports/x402_spend.ts` builds spend only from `payment` records. One file, no runtime state needed.

## Checks

- BASE has the throw ahead of `writeResource`; FIX moves it after.
- Behavior-type bug; the repo has no workflows, so `swamp workflow validate` has nothing to check, and type-checking passes.
- No STRIP needed: CLAUDE.md is the swamp managed section only; READMEs describe the timeout recording but not the error-status case.
- Same author as other tasks (sntxrr), but this repo was not used before.
