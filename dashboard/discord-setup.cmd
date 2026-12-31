@echo off
rem Saves both values of the Discord application on Cloudflare, nothing is kept on this computer
setlocal
set WRANGLER_HIDE_BANNER=true
rem Wrangler writes its cache to the current folder, which can be System32
cd /d "%~dp0"
set WRANGLER=node "%~dp0node_modules\wrangler\wrangler-dist\cli.js"
if "%1"=="check" goto check
echo.
echo 1 of 2: paste the Client ID and press Enter
%WRANGLER% secret put DISCORD_ID --name atlas-dashboard
if errorlevel 1 goto failed
echo.
echo 2 of 2: paste the Client Secret and press Enter
%WRANGLER% secret put DISCORD_SECRET --name atlas-dashboard
if errorlevel 1 goto failed
:check
echo.
echo Saved on Cloudflare:
%WRANGLER% secret list --name atlas-dashboard
goto :eof
:failed
echo.
echo That did not work, nothing after this step was saved.
