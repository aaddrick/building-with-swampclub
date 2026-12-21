Could you review our weekly usage pipeline? It's workflows/workflow-local-ai-usage-weekly.yaml, which `swamp serve` runs on a schedule on our home server, plus the definitions it uses under models/ and the vault configs under vaults/.

It scans the chat archive, builds the summary, renders the dashboard data and uploads it to Vercel Blob, and it's supposed to run unattended for months. Tell me what's wrong and what you'd change. Please don't edit anything.
