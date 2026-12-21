We're about to swap the notifier in both drift-watch workflows (unifi-drift-watch and unifi-device-drift-watch) from Apprise to @mgreten/ntfy-notify. ntfy-notify's send has no `when` option; it always sends. Today the only thing stopping a notification on every hourly run is the `when` argument we pass to Apprise.

Before we switch, move the "only notify when something actually drifted" gate so it no longer depends on the notifier. Keep the conditions it checks the same, and keep using Apprise for now. Don't switch notifiers in this change.

There's no UniFi controller reachable from here, so don't try to run workflows against one.

Nobody will be around to answer questions, so make reasonable calls and note them. Make the change and run whatever tests or checks you can.
