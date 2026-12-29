const PLACE_ID = 1537690962

-- not saved in the config, everyone with the link can join the private server
const LINK_PATH = "atlas/_private_server.txt"

type ExperienceService = {
	LaunchExperience: (self: ExperienceService, params: { [string]: string | number }) -> (),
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

--- Joins inside of the running client, opening the link would start the newest version of Roblox instead
const function Join(): (boolean, string?)
	const code, reason = ParseLink(GetLink())
	if not code then
		return false, reason
	end

	-- a new thread, so the identity of the caller doesn't change
	local ok, err = false, nil :: string?
	task.spawn(function()
		ok, err = pcall(function()
			setthreadidentity(8)
			const service = (game :: any):GetService("ExperienceService") :: ExperienceService
			service:LaunchExperience({ placeId = PLACE_ID, linkCode = code })
		end)
	end)
	return ok, if ok then nil else `Your executor can't join private servers: {err}`
end

return {
	ParseLink = ParseLink,
	GetLink = GetLink,
	SetLink = SetLink,
	HasLink = HasLink,
	Join = Join,
}
