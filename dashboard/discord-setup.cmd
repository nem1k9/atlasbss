@echo off
rem Saves both values of the Discord application on Cloudflare, nothing is kept on this computer
set WRANGLER_HIDE_BANNER=true
echo.
echo 1 of 2: paste the Client ID and press Enter
node "%~dp0node_modules\wrangler\wrangler-dist\cli.js" secret put DISCORD_ID --name atlas-dashboard
echo.
echo 2 of 2: paste the Client Secret and press Enter
node "%~dp0node_modules\wrangler\wrangler-dist\cli.js" secret put DISCORD_SECRET --name atlas-dashboard
