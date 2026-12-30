# Atlas dashboard

A website for one or more accounts: honey, graphs, the hive, planters, quests, items, logs and (if it is allowed in the script) every setting.
It runs on Cloudflare Workers with one Durable Object for each key, the free plan is enough for a few accounts.

- `src/`: the server. The script posts to `/api/push`, the page listens on `/api/ws`.
- `public/`: the page, without a build step.
- `test/server.mjs [url]`: tests for the server. `test/demo.mjs [url]`: a pretend account.

```
npm install
npx wrangler dev      # local, add --persist-to with a short path on Windows
npx wrangler deploy   # your own copy, then change the address in src/integrations/init.luau
```

Whoever has the link (the key is after the #) can see the account. Data of an account is deleted 30 days after it was last seen, graphs after 14 days.
