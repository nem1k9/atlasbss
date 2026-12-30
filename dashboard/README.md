# Atlas dashboard

A website for one or more accounts: honey, planters, nectars, quests, items, logs, the hive, stickers, beequips, an hourly report,
a comparison of hives, a few calculators and (if it is allowed in the script) every setting.
It runs on Cloudflare Workers with one Durable Object for each person, the free plan is enough for a few accounts.

- `src/`: the server. The script posts to `/api/push`, the page listens on `/api/ws`. `/api/icons` finds pictures on Roblox, `/api/share` has shared hives.
- `public/`: the page, without a build step. `app.js` has the frame and the home page, `account.js` an account and `dialogs.js` what opens above it.
- `test/discord.mjs`: a pretend Discord for local tests. `test/server.mjs [url]`: tests for the server. `test/demo.mjs [url]`: three pretend accounts.

```
npm install
npx wrangler dev      # local, add --persist-to with a short path on Windows
npx wrangler deploy   # your own copy, then change the address in src/integrations/init.luau
```

People sign in with Discord, and only see their own accounts. The site makes an API key for each of them, which goes into the script.
Your own copy needs an application on https://discord.com/developers/applications with the redirect `https://<your address>/api/callback`,
then `npx wrangler secret put DISCORD_ID` and `npx wrangler secret put DISCORD_SECRET` (`discord-setup.cmd` does both).

Data of an account is deleted 30 days after it was last seen, graphs after 14 days
and the details of the hourly report after about a day. A shared hive stays until it is removed on the home page.

The icons in `public/icons.js` are from [Lucide](https://lucide.dev) (ISC license, the text is in the file).
Pictures of the game are loaded from Roblox. `public/game.js` only has their numbers, the script sends the ones that are newer.
