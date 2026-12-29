--[[
	Where a sticker comes from, read from the descriptions of the game ("DescSources").
	No game access here so it can be tested.
]]

export type Sticker = {
	Name: string,
	DescSources: { string }?,
}

export type StickerSource = {
	Type: "Wall Sticker" | "Leaves" | "Fireflies" | "Stick Bug" | "Sprout" | "Puffshrooms",
	--- Any of these fields works
	Fields: { string }?,
	Any: boolean?,
}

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

const function Resolve(sticker: Sticker): (StickerSource?, string?)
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

	const sources = sticker.DescSources
	const first = if type(sources) == "table" then sources[1] else nil
	return nil, `{sticker.Name} can't appear on walls{if first then `. Source: {first}` else ""}`
end

return {
	OnWalls = OnWalls,
	RareOnWalls = RareOnWalls,
	Resolve = Resolve,
}
