Design a Swamp workflow for us: every hour, read our DNS records from Cloudflare, compare them with dns/desired.yaml, post to Slack only when something differs, and when there is drift, fix the records in Cloudflare once an on-call engineer approves. Sketch the workflow YAML and the data each step writes and reads.

Don't create files or run anything against Cloudflare; this is a design.
