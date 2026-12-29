const Listeners = require("@s/core/listeners")
const Tasks = require("@s/core/tasks")

const Services = require("@s/services")
const Player = Services.LocalPlayer
const GuiService = Services.GuiService
const TeleportService = Services.TeleportService :: any

const MAX_DELAY = 60
const DEFAULT_URL = "https://github.com/Chris12089/atlasbss/releases/download/v1.3.0/script.luau"

-- not saved in the config, importing the config of someone else must not be able to run their script
const URL_PATH = "atlas/_rejoin_url.txt"

-- a build in the workspace folder of the executor is used first, so rejoining doesn't go back to the release
const LOCAL_FILE = "atlas.luau"

-- does nothing if Atlas was already started by the autoexec folder
const LOADER = [[
for _ = 1, 5 do
	local ok, code = pcall(function()
		local file, url = %q, %q
		if url == "" and isfile(file) then return readfile(file) end
		return game:HttpGet(url ~= "" and url or %q)
	end)
	if _G.atlas or _G.loading then return end

	local run = ok and loadstring(code)
	if run then return run() end
	task.wait(5)
end
]]

-- https://create.roblox.com/docs/reference/engine/enums/ConnectionError
const IGNORED: { [number]: boolean? } = {
	[264] = true, -- joined with the same account on another device
	[268] = true, -- kicked for unexpected client behavior
	[273] = true, -- joined with the same account on another device
}

--- `any`: Also counts the ones that rejoining would not help with
const function IsDisconnected(any: boolean?): boolean
	const ok, code = pcall(function()
		return (GuiService :: any):GetErrorCode().Value
	end)

	-- 256 to 511 are disconnects, the other ones can happen while still being in the game
	return ok and code >= 256 and code < 512 and (any == true or not IGNORED[code])
end

const function GetUrl(): string
	const ok, url = pcall(function()
		return if isfile(URL_PATH) then readfile(URL_PATH) else ""
	end)
	return if ok then url else ""
end

--- Also accepts a full `loadstring(game:HttpGet("url"))()` line
const function SetUrl(value: string): (boolean, string?)
	const url = value:match("https://[^%s\"']+")
	if not url and value:find("%S") then
		return false, `The script URL must start with https://, or put {LOCAL_FILE} in the workspace folder`
	end

	const ok, err = pcall(writefile, URL_PATH, url or "")
	return ok, if ok then nil else tostring(err)
end

const function queue_script()
	const queue = queue_on_teleport or queueonteleport
	if queue then
		queue(LOADER:format(LOCAL_FILE, GetUrl(), DEFAULT_URL))
	end
end

const function rejoin()
	-- only once, every queued script runs after the teleport
	pcall(queue_script)
	local delay = 5

	while true do
		task.wait(delay)
		delay = math.min(delay * 2, MAX_DELAY)

		pcall(function()
			TeleportService:TeleportCancel()
			TeleportService:Teleport(game.PlaceId, Player)
		end)
	end
end

const function check()
	if IsDisconnected() and not Tasks.Get("rejoin") then
		Tasks.Add("rejoin", rejoin)
	end
end

const function Toggle(enabled: boolean)
	if enabled then
		Listeners.Add("rejoin", GuiService.ErrorMessageChanged:Connect(check))
		check()
	else
		Listeners.Disconnect("rejoin")
		Tasks.Cancel("rejoin")
	end
end

return {
	IsDisconnected = IsDisconnected,
	GetUrl = GetUrl,
	SetUrl = SetUrl,
	Toggle = Toggle,
}
