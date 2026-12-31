const Listeners = require("@s/core/listeners")
const Tasks = require("@s/core/tasks")
const PrivateServer = require("@s/features/private_server")

const Services = require("@s/services")
const Player = Services.LocalPlayer
const GuiService = Services.GuiService
const TeleportService = Services.TeleportService :: any

const MAX_DELAY = 60

-- the game closes within a second when joining works, phones can be slower
const REACT_SECONDS = 12
const PRIVATE_TRIES = 3
const NO_PERMISSION = 524

const DEFAULT_URL = "https://raw.githubusercontent.com/nem1k9/atlasbss/loader/atlas.luau"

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

-- Failing to join a private server leaves the game and stays at an error, only queued scripts still run there.
-- Tries again and then joins a public server, which is better than not farming at all
const WATCHER = [[
local source, tries, no_permission, loader, place, link = %q, %d, %d, %q, %d, %q
local gui = game:GetService("GuiService")
local queue = queue_on_teleport or queueonteleport

for _ = 1, 120 do
	task.wait(1)
	if game:IsLoaded() then return end

	local ok, code = pcall(function() return gui:GetErrorCode().Value end)
	if ok and code >= 512 and code < 768 then
		task.wait(5)
		local params = { placeId = place }

		if tries > 1 and code ~= no_permission then
			params.linkCode = link
			queue(source:format(source, tries - 1, no_permission, loader, place, link))
		end

		queue(loader)
		pcall(setthreadidentity, 8)
		game:GetService("ExperienceService"):LaunchExperience(params)
		return
	end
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

local queued = false

const function get_loader(): string
	return LOADER:format(LOCAL_FILE, GetUrl(), DEFAULT_URL)
end

--- Only once, every queued script runs after the teleport
const function queue_script()
	const queue = queue_on_teleport or queueonteleport
	if queue and not queued then
		queued = true
		queue(get_loader())
	end
end

local watched: string? = nil
local joining = false

--- Only once for each link, every queued script runs after joining
const function queue_watcher(code: string)
	const queue = queue_on_teleport or queueonteleport
	if queue and watched ~= code then
		watched = code
		queue(WATCHER:format(WATCHER, PRIVATE_TRIES, NO_PERMISSION, get_loader(), PrivateServer.PlaceId, code))
	end
end

const function try_ways(code: string, on_step: ((string) -> ())?): string
	const ways: { { Name: string, Run: (string) -> (boolean, string?) } } = {
		{ Name = "join", Run = PrivateServer.Launch },
	}
	if PrivateServer.IsPhone() then
		table.insert(ways, { Name = "app link", Run = PrivateServer.DetectLink })
		table.insert(ways, { Name = "phone link", Run = PrivateServer.OpenLink })
	end

	const results = {}
	for i, way in ways do
		if on_step then
			on_step(`Way {i} of {#ways}: {way.Name}, up to {REACT_SECONDS} seconds`)
		end

		const ok, err = way.Run(code)
		if ok then
			pcall(queue_script)
			pcall(queue_watcher, code)
			--this ends here when it worked, because the game closes
			task.wait(REACT_SECONDS)
		end
		--players share screenshots of this, the code must not be in it
		const failure = string.gsub(err or "failed", code, "***")
		table.insert(results, `{way.Name}: {if not ok then failure elseif err then `no reaction, {failure}` else "no reaction"}`)
	end
	return table.concat(results, "\n")
end

--- Atlas starts again after joining. Only returns when it didn't work, which takes a while
const function JoinPrivate(on_step: ((string) -> ())?): string
	const code, reason = PrivateServer.ParseLink(PrivateServer.GetLink())
	if not code then
		return reason or "There is no link"
	elseif joining then
		return "Already trying to join, wait a moment"
	end

	joining = true
	const _, results = pcall(try_ways, code, on_step)
	joining = false
	return `Roblox didn't join.\n{results}`
end

const function rejoin()
	pcall(queue_script)
	local delay = 5

	if PrivateServer.HasLink() then
		task.wait(delay)
		JoinPrivate()
		delay = REACT_SECONDS
	end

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
	JoinPrivate = JoinPrivate,
	Toggle = Toggle,
}
