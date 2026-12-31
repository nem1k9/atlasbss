const UserInputService = require("@s/services").UserInputService

const PLACE_ID = 1537690962

-- not saved in the config, everyone with the link can join the private server
const LINK_PATH = "atlas/_private_server.txt"

type ExperienceService = {
	LaunchExperience: (self: ExperienceService, params: { [string]: string | number }) -> string?,
}

--- Returns the link code, or why there is none.
--- `old`: The code to replace, pasting without clearing the text box leaves the old link next to the new one
const function ParseLink(text: string, old: string?): (string?, string?)
	local code: string? = nil

	--links can touch each other, the start of the next one would become a part of the code
	for part in text:gsub("%a+://", " %0"):gmatch("%S+") do
		const found = part:match("[?&]privateServerLinkCode=([%w_%-]+)")
			or part:match("[?&]linkCode=([%w_%-]+)")
			or part:match("^%d+$")

		if found and (not code or found ~= old) then
			code = found
		end
	end

	if code then
		return code, nil
	elseif text:find("share") and text:find("code=") then
		return nil, "Open this link in a browser first and copy the address that has privateServerLinkCode in it"
	end
	return nil, "The link needs to have privateServerLinkCode in it"
end

const function GetLink(): string
	const ok, link = pcall(function()
		return if isfile(LINK_PATH) then readfile(LINK_PATH) else ""
	end)
	return if ok then link else ""
end

--- An empty link removes the saved one
const function SetLink(text: string): (boolean, string?)
	local link = ""

	if text:find("%S") then
		const old = ParseLink(GetLink())
		const code, reason = ParseLink(text, old)
		if not code then
			return false, reason
		end
		link = `https://www.roblox.com/games/{PLACE_ID}?privateServerLinkCode={code}`
	end

	const ok, err = pcall(function()
		-- stylua: ignore
		if not isfolder("atlas") then makefolder("atlas") end
		writefile(LINK_PATH, link)
	end)
	return ok, if ok then nil else tostring(err)
end

--- Enough to compare it with the real link, the text box is too small to show all of it
const function GetEnding(): string?
	const code = ParseLink(GetLink())
	return if code then code:sub(-4) else nil
end

const function HasLink(): boolean
	return ParseLink(GetLink()) ~= nil
end

--- Runs in a new thread, so the identity of the caller doesn't change
const function elevated(fn: () -> ()): (boolean, string?)
	local ok, err = false, nil :: string?
	task.spawn(function()
		ok, err = pcall(function()
			setthreadidentity(8)
			fn()
		end)
	end)
	return ok, if ok then nil else tostring(err)
end

--- Joins inside of the running client, opening the link would start the newest version of Roblox instead.
--- Joining closes the game and every script in it within a second, but phones only start it after leaving the game
const function Launch(code: string): (boolean, string?)
	local attempt: string? = nil
	const ok, err = elevated(function()
		const service = (game :: any):GetService("ExperienceService") :: ExperienceService
		attempt = service:LaunchExperience({ placeId = PLACE_ID, linkCode = code })
	end)

	--Roblox always answers with the id of the attempt, without one the call never got there
	return ok, if ok and type(attempt) ~= "string" then "the executor swallowed it" else err
end

--- What the leave button of the Roblox menu does, phones join from their home screen after that
const function Leave(): (boolean, string?)
	return elevated(function()
		(game :: any):Shutdown()
	end)
end

const function IsPhone(): boolean
	local platform: Enum.Platform? = nil
	elevated(function()
		platform = (UserInputService :: any):GetPlatform()
	end)

	if platform then
		return platform == Enum.Platform.Android or platform == Enum.Platform.IOS
	end
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

return {
	PlaceId = PLACE_ID,
	ParseLink = ParseLink,
	GetLink = GetLink,
	SetLink = SetLink,
	HasLink = HasLink,
	GetEnding = GetEnding,
	Launch = Launch,
	Leave = Leave,
	IsPhone = IsPhone,
}
