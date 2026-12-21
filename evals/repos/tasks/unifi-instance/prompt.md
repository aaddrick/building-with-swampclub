The snapshot job in unifi-drift-watch carries a comment saying its position is load-bearing and that the jobs must not be reordered. We want to be free to reorder these jobs, or run snapshot alongside compare, without the drift alert breaking.

Find out why the order matters and fix the cause, not just the comment. Update anything in this repo that depends on what you change.

There's no UniFi controller reachable from here, so don't try to run methods or workflows against one.

Nobody will be around to answer questions, so make reasonable calls and note them. Make the change and run whatever tests or checks you can.
