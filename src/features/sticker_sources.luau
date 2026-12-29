--[[
	Where a sticker comes from, read from the descriptions of the game ("DescSources").
	No game access here so it can be tested.
]]

export type Sticker = {
	Name: string,
	DescSources: { string }?,
}

export type StickerSource = {
	Type: "Wall Sticker" | "Leaves" | "Fireflies" | "Stick Bug" | "Sprout" | "Puffshrooms" | "Bee Sticker",
	--- Any of these fields works
	Fields: { string }?,
	Any: boolean?,
}

--- Which bee can find it. `Name` is nil if any bee of that kind works
export type BeeNeed = { Name: string?, Gifted: boolean, Mutated: boolean }

const WALL = "^Hidden Sticker"

const function find(sticker: Sticker, pattern: string): string?
	const sources = sticker.DescSources
	if type(sources) == "table" then
		for _, source in sources do
			if type(source) == "string" and string.find(source, pattern) then
				return source
			end
		end
	end
	return nil
end

--- Stickers of bees never have this source
const function OnWalls(sticker: Sticker): boolean
	return find(sticker, WALL) ~= nil
end

--- "Rare", "Very Rare" and everything above it. "Uncommon" isn't rare
const function RareOnWalls(sticker: Sticker): boolean
	const source = find(sticker, WALL)
	return source ~= nil and string.find(source, "Rare", 1, true) ~= nil
end

--- Atlas can collect another one from walls, leaves or fireflies, and it isn't rare there
const function EasyToReplace(sticker: Sticker): boolean
	for _, source in sticker.DescSources or {} do
		if
			not string.find(source, "Rare", 1, true)
			and (
				string.find(source, WALL)
				or string.find(source, "^Gathering Leaves in ")
				--the ones with a date can't be found during the rest of the year
				or source == "Chasing Fireflies"
			)
		then
			return true
		end
	end
	return false
end

--- "Found by Gifted Diamond Bee on the Mountain Top Field (Rare)" -> the bee and where it has to gather
const function ParseBee(source: string): (BeeNeed?, { string }?)
	const text = string.match(source, "^Found by (.+)$")
	if not text then
		return nil, nil
	end

	local name = string.match(text, "^(.-)%s*Bees?%f[%A]") or ""
	const gifted = string.find(name, "Gifted", 1, true) ~= nil
	const mutated = string.find(name, "Mutated", 1, true) ~= nil or string.find(name, "Radioactive", 1, true) ~= nil
	for _, prefix in { "Gifted", "Mutated", "Radioactive" } do
		name = string.gsub(name, `^{prefix}%s*`, "")
	end

	const where = string.match(string.gsub(text, "%s*%b()$", ""), " [io]n the (.+)$")
	local fields: { string }?
	if where then
		const list: { string } = {}
		for _, field in string.split(where, " or ") do
			const field_name = string.gsub(field, "^the ", "")
			table.insert(list, field_name)
		end
		fields = list
	end
	return { Name = if name ~= "" then name else nil, Gifted = gifted, Mutated = mutated }, fields
end

--- `has_bee`: only sources of bees that are in the hive are used
const function find_bee(sticker: Sticker, has_bee: (BeeNeed) -> boolean): StickerSource?
	for _, source in sticker.DescSources or {} do
		const bee, fields = ParseBee(source)
		if bee and has_bee(bee) then
			return { Type = "Bee Sticker", Fields = fields, Any = if fields then nil else true }
		end
	end
	return nil
end

const function Resolve(sticker: Sticker, has_bee: ((BeeNeed) -> boolean)?): (StickerSource?, string?)
	if OnWalls(sticker) then
		return { Type = "Wall Sticker" }, nil
	end

	const leaves = find(sticker, "^Gathering Leaves in ")
	if leaves then
		const text = string.gsub(string.gsub(leaves, "^Gathering Leaves in ", ""), "%s*%b()$", "")
		if text == "any field" then
			return { Type = "Leaves", Any = true }, nil
		end

		const fields: { string } = {}
		for _, field in string.split(text, " or ") do
			const name = string.gsub(field, "^the ", "")
			table.insert(fields, name)
		end
		return { Type = "Leaves", Fields = fields }, nil
	end

	--star signs only drop between two dates
	if find(sticker, "^Chasing Fireflies$") or find(sticker, "^Chasing Fireflies %(") then
		return { Type = "Fireflies" }, nil
	elseif find(sticker, "^Dropped by Stick Nymphs") then
		return { Type = "Stick Bug" }, nil
	elseif find(sticker, "^Sprouts") then
		return { Type = "Sprout" }, nil
	elseif find(sticker, "^Puffshrooms") then
		return { Type = "Puffshrooms" }, nil
	end

	const bee_source = if has_bee then find_bee(sticker, has_bee) else nil
	if bee_source then
		return bee_source, nil
	end

	const sources = sticker.DescSources
	const first = if type(sources) == "table" then sources[1] else nil
	return nil, `{sticker.Name} can't appear on walls{if first then `. Source: {first}` else ""}`
end

return {
	OnWalls = OnWalls,
	RareOnWalls = RareOnWalls,
	EasyToReplace = EasyToReplace,
	ParseBee = ParseBee,
	Resolve = Resolve,
}
