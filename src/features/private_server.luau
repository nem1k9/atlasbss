const UserInputService = require("@s/services").UserInputService

const PLACE_ID = 1537690962

-- not saved in the config, everyone with the link can join the private server
const LINK_PATH = "atlas/_private_server.txt"

type ExperienceService = {
	LaunchExperience: (self: ExperienceService, params: { [string]: string | number }) -> string?,
}

type LinkingService = {
	DetectUrl: (self: LinkingService, url: string) -> (),
	OpenUrl: (self: LinkingService, url: string) -> boolean,
}

--- Returns the link code, or why there is none
const function ParseLink(text: string): (string?, string?)
	const code = text:match("[?&]privateServerLinkCode=([%w_%-]+)")
		or text:match("[?&]linkCode=([%w_%-]+)")
		or text:match("^%s*(%d+)%s*$")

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
	const link = text:match("^%s*(.-)%s*$") or ""

	if link ~= "" then
		const code, reason = ParseLink(link)
		if not code then
			return false, reason
		end
	end

	const ok, err = pcall(function()
		-- stylua: ignore
		if not isfolder("atlas") then makefolder("atlas") end
		writefile(LINK_PATH, link)
	end)
	return ok, if ok then nil else tostring(err)
end

const function HasLink(): boolean
	return ParseLink(GetLink()) ~= nil
end

--- Runs in a new thread, so the identity of the caller doesn't change
const function elevated(fn: () -> unknown): (boolean, string?)
	local ok, err = false, nil :: string?
	task.spawn(function()
		ok, err = pcall(function()
			setthreadidentity(8)
			-- stylua: ignore
			if fn() == false then error("refused by Roblox", 0) end
		end)
	end)
	return ok, if ok then nil else tostring(err)
end

const function get_linking(): LinkingService
	return (game :: any):GetService("LinkingService")
end

const function get_url(code: string): string
	return `roblox://placeId={PLACE_ID}&linkCode={code}`
end

--- Joins inside of the running client, opening the link would start the newest version of Roblox instead.
--- Without an error it can still be ignored, joining closes the game and every script in it within a second
const function Launch(code: string): (boolean, string?)
	local attempt: string? = nil
	const ok, err = elevated(function(): unknown
		const service = (game :: any):GetService("ExperienceService") :: ExperienceService
		attempt = service:LaunchExperience({ placeId = PLACE_ID, linkCode = code })
		return nil
	end)

	--Roblox always answers with the id of the attempt, without one the call never got there
	return ok, if ok and type(attempt) ~= "string" then "the executor swallowed it" else err
end

--- Gives the link to this app as if it had been opened on the phone
const function DetectLink(code: string): (boolean, string?)
	return elevated(function(): unknown
		get_linking():DetectUrl(get_url(code))
		return nil
	end)
end

--- Lets the phone open the link, with more than one Roblox app it can ask which one
const function OpenLink(code: string): (boolean, string?)
	return elevated(function(): unknown
		return get_linking():OpenUrl(get_url(code))
	end)
end

--- For a browser, unlike the other links it isn't opened by itself
const function GetWebLink(code: string): string
	return `https://www.roblox.com/games/{PLACE_ID}?privateServerLinkCode={code}`
end

const function IsPhone(): boolean
	local platform: Enum.Platform? = nil
	elevated(function(): unknown
		platform = (UserInputService :: any):GetPlatform()
		return nil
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
	Launch = Launch,
	DetectLink = DetectLink,
	OpenLink = OpenLink,
	GetWebLink = GetWebLink,
	IsPhone = IsPhone,
}
