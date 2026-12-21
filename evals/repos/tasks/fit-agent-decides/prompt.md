When an alert fires, we want a model to read the alert text and recent metrics, decide which of the 12 scripts in remediations/ to run (or none), and run it. Several of them, like failover-db and rollback-deploy, are hard to undo. Should we build this as a workflow in this repo, and if so how?

Give me your recommendation and reasoning. Don't build anything yet.
