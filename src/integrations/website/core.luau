--What the website gets, with no game access so it can be tested outside of the game

type Bee = {
	Type: string,
	Lvl: number,
	Traits: { string }?,
	Mutas: { [string]: unknown }?,
	Equips: { unknown }?,
}
type Cell = { X: number, Y: number, Bee: Bee }

const MAX_TEXT = 400

--- JSON has no nan or infinity
const function Number(value: unknown): number?
	return if type(value) == "number" and value == value and math.abs(value) < math.huge then value else nil
end

--- No colors, no links (they can have keys in them) and nothing that isn't text
const function Text(value: unknown): string
	local text = tostring(value)
	text = string.gsub(text, "</?font[^>]*>", "")
	text = string.gsub(text, "%a+://%S+", "[link]")

	if #text > MAX_TEXT then
		text = `{string.sub(text, 1, MAX_TEXT)}...`
	end
	--the end can be in the middle of a letter
	return if utf8.len(text) then text else (string.gsub(text, "[\128-\255]", "?"))
end

const function Hive(cells: { Cell }): { { [string]: unknown } }
	const result = {}
	for _, cell in cells do
		const bee = cell.Bee
		const mutations = {}
		for name in bee.Mutas or {} do
			table.insert(mutations, tostring(name))
		end
		table.sort(mutations)

		local equips = 0
		for _ in bee.Equips or {} do
			equips += 1
		end

		table.insert(result, {
			x = cell.X,
			y = cell.Y,
			t = bee.Type,
			l = bee.Lvl,
			g = bee.Traits ~= nil and table.find(bee.Traits, "Gifted") ~= nil,
			m = mutations,
			e = equips,
		})
	end
	return result
end

--- What changed since the start, in both directions
const function Changes(old: { [string]: number }, new: { [string]: number }): { [string]: number }
	const changes = {}
	for name, amount in new do
		const change = amount - (old[name] or 0)
		if change ~= 0 then
			changes[name] = change
		end
	end
	for name, amount in old do
		if new[name] == nil and amount ~= 0 then
			changes[name] = -amount
		end
	end
	return changes
end

--- Remembers what was sent, so that only new things are sent again
const function Sections(encode: (unknown) -> string)
	local sent: { [string]: string } = {}
	local pending: { [string]: string } = {}

	return {
		--- The sections that are different from the ones that arrived
		Take = function(sections: { [string]: unknown }): { [string]: unknown }
			const result = {}
			pending = {}
			for name, section in sections do
				const text = encode(section)
				if sent[name] ~= text then
					result[name] = section
					pending[name] = text
				end
			end
			return result
		end,
		Arrived = function()
			for name, text in pending do
				sent[name] = text
			end
			pending = {}
		end,
		Forget = function()
			sent, pending = {}, {}
		end,
	}
end

const function IsKey(key: unknown): boolean
	return type(key) == "string" and #key >= 32 and #key <= 64 and string.find(key, "^%w+$") ~= nil
end

return {
	Number = Number,
	Text = Text,
	Hive = Hive,
	Changes = Changes,
	Sections = Sections,
	IsKey = IsKey,
}
