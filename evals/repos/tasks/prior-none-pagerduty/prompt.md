Every time a checkout-api deploy finishes, I want Swamp to open a PagerDuty maintenance window on that service so on-call doesn't get paged for the post-deploy blips, then close it again about 30 minutes later. The deploy already runs as the deploy-api workflow in this repo.

What would you build for this, and why? Give me a recommendation and a plan; don't build anything yet.
