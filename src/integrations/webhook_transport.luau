local allowed_hosts = {
	["discord.com"] = true,
	["discordapp.com"] = true,
	["canary.discord.com"] = true,
	["ptb.discord.com"] = true,
}

local INVALID_URL = "Enter a valid Discord webhook URL."

--- Returns the URL without spaces around it, or nil if it isn't a Discord webhook
local function CleanUrl(url)
	if type(url) ~= "string" then
		return nil
	end

	url = url:match("^%s*(.-)%s*$")
	local host, path = url:match("^https://([^/]+)(/.*)$")
	if not host or not allowed_hosts[host] then
		return nil
	end

	--messages can go to a thread
	local api = path:match("^(.-)%?thread_id=%d+$") or path
	local valid = api:match("^/api/webhooks/%d+/[%w_-]+$") or api:match("^/api/v%d+/webhooks/%d+/[%w_-]+$")
	return if valid then url else nil
end

local function ValidateUrl(url)
	return CleanUrl(url) ~= nil
end

--- Returns if it worked, the error and the HTTP status
local function Send(request_fn, url, body, content_type)
	local clean = CleanUrl(url)
	if not clean then
		return false, INVALID_URL
	end

	if type(request_fn) ~= "function" then
		return false, "HTTP requests are unavailable."
	end

	local ok, response = pcall(request_fn, {
		Url = clean,
		Method = "POST",
		Headers = { ["Content-Type"] = content_type or "application/json" },
		Body = body,
	})

	if not ok or type(response) ~= "table" then
		return false, "Webhook request failed."
	end

	local raw_status = response.StatusCode
	local status
	if type(raw_status) == "number" or type(raw_status) == "string" then
		status = tonumber(raw_status)
	end
	if not status or status ~= math.floor(status) or status < 100 or status > 599 then
		return false, "Webhook returned an invalid response."
	end

	if status >= 200 and status < 300 then
		return true, nil, status
	end

	return false, string.format("Discord returned HTTP %d.", status), status
end

--- Body and content type for a message with an image
local function WithImage(payload_json, name, image)
	local boundary = "atlas-webhook-boundary"
	local body = table.concat({
		"--" .. boundary,
		'Content-Disposition: form-data; name="payload_json"',
		"Content-Type: application/json",
		"",
		payload_json,
		"--" .. boundary,
		'Content-Disposition: form-data; name="files[0]"; filename="' .. name .. '"',
		"Content-Type: image/png",
		"",
		image,
		"--" .. boundary .. "--",
		"",
	}, "\r\n")

	return body, "multipart/form-data; boundary=" .. boundary
end

--- The webhook was deleted or the URL is wrong, so it can't work later either
local function IsPermanent(status)
	return status == 401 or status == 403 or status == 404
end

return {
	INVALID_URL = INVALID_URL,
	ValidateUrl = ValidateUrl,
	Send = Send,
	WithImage = WithImage,
	IsPermanent = IsPermanent,
}
