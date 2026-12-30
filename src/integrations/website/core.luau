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
		const names = {}
		for _, file: any in bee.Equips or {} do
			equips += 1
			if type(file) == "table" and type(file.T) == "string" then
				table.insert(names, file.T)
			end
		end

		table.insert(result, {
			x = cell.X,
			y = cell.Y,
			t = bee.Type,
			l = bee.Lvl,
			g = bee.Traits ~= nil and table.find(bee.Traits, "Gifted") ~= nil,
			m = mutations,
			e = equips,
			q = if #names > 0 then names else nil,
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

--- The number of an image on Roblox, the website loads the pictures with it
const function IconID(icon: unknown): string?
	if type(icon) ~= "string" then
		return nil
	end
	return string.match(icon, "^rbxassetid://(%d+)") or string.match(icon, "[?&]id=(%d+)")
end

--- Tasks of the same quest together, in the order of the game
const function GroupQuests(reports: { any }, clean: (unknown) -> string): { any }
	const quests, by_title = {}, {}
	for _, report in reports do
		local quest = by_title[report.Title]
		if not quest then
			quest = { t = clean(report.Title), n = report.NPC, x = report.Xmas or nil, k = {} }
			by_title[report.Title] = quest
			table.insert(quests, quest)
		end

		const amount = Number(report.Amount)
		table.insert(quest.k, {
			d = clean(report.Description),
			p = math.floor(math.clamp(Number(report.Progress) or 0, 0, 1) * 1000) / 1000,
			c = if amount then math.min(Number(report.Done) or 0, amount) else nil,
			a = amount,
			s = report.Status,
			r = report.Reason,
		})
	end
	return quests
end

export type BeequipFile = { T: string, Q: number, IDs: { number }?, UC: number? }
type CaseEntry = { IDs: { number }?, File: BeequipFile? }

const function beequip_id(ids: { number }?): string?
	return if ids and #ids > 0 then table.concat(ids, "-") else nil
end

--- The case only has the ids of the equipped ones, the rest is in the bee that wears it
const function Beequips(
	beequips: { Case: { CaseEntry }, Storage: { BeequipFile }, Inbox: { BeequipFile } },
	cells: { Cell },
	level: (name: string) -> number?
): { [string]: { any } }
	const worn = {}
	for _, cell in cells do
		for _, file: any in cell.Bee.Equips or {} do
			const id = if type(file) == "table" then beequip_id(file.IDs) else nil
			if id then
				worn[id] = { File = file, Bee = cell.Bee.Type }
			end
		end
	end

	const function describe(file: BeequipFile, bee: string?): any
		return {
			n = file.T,
			--5 stars, the way the game shows it
			q = math.floor((Number(file.Q) or 0) * 50 + 1e-6) / 10,
			l = level(file.T),
			u = if (file.UC or 0) > 0 then file.UC else nil,
			b = bee,
		}
	end

	const case, storage, inbox = {}, {}, {}
	for _, entry in beequips.Case do
		const id = beequip_id(entry.IDs)
		const bee = if id then worn[id] else nil
		const file = entry.File or if bee then bee.File else nil
		if file then
			table.insert(case, describe(file, if bee then bee.Bee else nil))
		end
	end
	for _, file in beequips.Storage do
		table.insert(storage, describe(file))
	end
	for _, file in beequips.Inbox do
		table.insert(inbox, describe(file))
	end
	return { case = case, storage = storage, inbox = inbox }
end

const STEP_SECONDS = 10
const MAX_DETAIL_BUFFS = 16

--- Remembers every 10 seconds what happens, for the hourly report
const function Detail()
	local activity, honey, bag = "", {}, {}
	local buffs: { [string]: { number } } = {}
	local field: string?
	local counts: { [string]: number } = {}
	local gained = 0
	local step_start: number?

	const function next_step(share: number, active: { [string]: number })
		local best, most = "o", 0
		for name, count in counts do
			if count > most then
				best, most = name, count
			end
		end
		activity ..= best
		table.insert(honey, math.floor(gained))
		table.insert(bag, math.floor(math.clamp(Number(share) or 0, 0, 1) * 100))
		const steps = #honey

		local amount = 0
		for _ in buffs do
			amount += 1
		end
		for name, combo in active do
			if not buffs[name] then
				if amount >= MAX_DETAIL_BUFFS then
					continue
				end
				amount += 1
				buffs[name] = table.create(steps - 1, 0)
			end
			buffs[name][steps] = combo
		end
		for _, combos in buffs do
			combos[steps] = combos[steps] or 0
		end
		counts, gained = {}, 0
	end

	return {
		--- `kind`: "g" gathers, "c" converts and "o" is anything else
		Tick = function(
			now: number,
			kind: string,
			new_honey: number,
			current_field: string?,
			share: () -> number,
			active: () -> { [string]: number }
		)
			const start = step_start or now
			step_start = start
			counts[kind] = (counts[kind] or 0) + 1
			gained += new_honey
			if kind == "g" then
				field = current_field
			end
			if now - start >= STEP_SECONDS then
				step_start = now
				next_step(share(), active())
			end
		end,
		Take = function(): { [string]: unknown }?
			if activity == "" then
				return nil
			end
			const result = { a = activity, h = honey, b = bag, u = if next(buffs) then buffs else nil, f = field }
			activity, honey, bag, buffs, field = "", {}, {}, {}, nil
			return result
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
	IconID = IconID,
	GroupQuests = GroupQuests,
	Beequips = Beequips,
	Detail = Detail,
}
