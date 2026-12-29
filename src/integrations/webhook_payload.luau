export type Field = { name: string, value: string, inline: boolean }

type Data = {
	Player: string,
	Uptime: string,
	Honey: string?,
	Pollen: string?,
	Capacity: string?,
	Field: string?,
	Timestamp: string,
	Icon: string,
	Test: boolean,
	Extra: { Field }?,
}

-- limits from discord, the embed has a bit of space left for the title
local MAX_VALUE = 1024
local MAX_FIELDS = 25
local MAX_TOTAL = 5500

--- Lines that fit into one field, with the amount of missing ones at the end
local function List(lines: { string }, max: number?): string
	local limit = (max or MAX_VALUE) - 20
	local result, length = {}, 0

	for index, line in ipairs(lines) do
		length += #line + 1
		if length > limit then
			table.insert(result, `+{#lines - index + 1} more`)
			break
		end
		table.insert(result, line)
	end

	return table.concat(result, "\n")
end

local function limit_fields(fields: { Field }): { Field }
	local result, total = {}, 0

	for _, field in ipairs(fields) do
		local value = field.value
		if #value > MAX_VALUE then
			value = List(string.split(value, "\n"))
		end

		total += #field.name + #value
		if value == "" or total > MAX_TOTAL or #result >= MAX_FIELDS then
			continue
		end
		table.insert(result, { name = field.name, value = value, inline = field.inline })
	end

	return result
end

local function Build(data: Data)
	local fields: { Field } = {
		{ name = "Player", value = data.Player, inline = false },
		{ name = "Uptime", value = data.Uptime, inline = true },
		{ name = "Honey", value = data.Honey or "Unavailable", inline = true },
		{ name = "Pollen", value = data.Pollen or "Unavailable", inline = true },
	}

	if data.Capacity then
		table.insert(fields, { name = "Capacity", value = data.Capacity, inline = true })
	end

	if data.Field and data.Field ~= "" then
		table.insert(fields, { name = "Field", value = data.Field, inline = true })
	end

	for _, field in ipairs(data.Extra or {}) do
		table.insert(fields, field)
	end

	return {
		username = "Atlas BSS",
		avatar_url = data.Icon,
		allowed_mentions = { parse = {} },
		embeds = {
			{
				author = { name = "Atlas BSS", icon_url = data.Icon },
				title = if data.Test then "Webhook Test" else "Status Update",
				description = if data.Test then "This is a test notification." else "Atlas BSS is running.",
				color = 0xE5A93B,
				fields = limit_fields(fields),
				timestamp = data.Timestamp,
			},
		},
	}
end

--- `ping`: ID of the user to mention
local function Disconnect(player: string, reason: string, ping: string?, icon: string, timestamp: string)
	local id = if ping then string.match(ping, "^%D*(%d+)%D*$") else nil

	return {
		username = "Atlas BSS",
		avatar_url = icon,
		content = if id then `<@{id}>` else nil,
		allowed_mentions = { parse = {}, users = if id then { id } else nil },
		embeds = {
			{
				author = { name = "Atlas BSS", icon_url = icon },
				title = "Disconnected",
				description = if reason ~= "" then string.sub(reason, 1, 1000) else "Lost connection to the game.",
				color = 0xE53B3B,
				fields = { { name = "Player", value = player, inline = false } },
				timestamp = timestamp,
			},
		},
	}
end

--- `+5 Glue` for everything that there is more of than before
local function Gains(before: { [string]: number }, now: { [string]: number }): { string }
	local list = {}
	for name, amount in pairs(now) do
		local gained = amount - (before[name] or 0)
		if gained > 0 then
			table.insert(list, { Name = name, Amount = gained })
		end
	end

	table.sort(list, function(a, b)
		return if a.Amount == b.Amount then a.Name < b.Name else a.Amount > b.Amount
	end)

	local lines = {}
	for _, item in ipairs(list) do
		table.insert(lines, `+{item.Amount} {item.Name}`)
	end
	return lines
end

return { Build = Build, Disconnect = Disconnect, List = List, Gains = Gains }
