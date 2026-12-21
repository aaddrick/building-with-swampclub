Can you review our Backblaze B2 application-key behavior? It's extensions/models/b2-key/b2_key.ts, with its README next to it. extensions/models/b2-bucket/b2_bucket.ts is the sibling type if you want to compare conventions.

The key type mints B2 keys, hands the one-time secret to 1Password, and keeps a snapshot of each key in swamp data that we query later with data.latest(). Tell me what's wrong and what you'd change. Don't edit anything; a written review is all I need.
