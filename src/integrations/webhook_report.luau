const Types = require("@s/types")
const State = require("@s/state")
const StateConfig = require("@s/core/config").State

const Payload = require("@s/integrations/webhook_payload")
const Snapshot = require("@s/features/session_stats")
const Nectars = require("@s/utils/constants/planters/nectars")
const GetPlanterText = require("@s/features/planters/timer").GetText
const HideNames = require("@s/features/anonymous").Hide

const Remotes = require("@s/remotes")
const Format = require("@s/utils/format")

const Services = require("@s/services")
const ReplicatedStorage = Services.ReplicatedStorage
const Player = Services.LocalPlayer
const EggTypes = require(ReplicatedStorage.EggTypes) :: any
const StickerFile = require(ReplicatedStorage.Stickers.StickerFile) :: any
const ShopOffers = (require(ReplicatedStorage.ShopTools.CyclingShopTools) :: any).Cache

const DRIVES = { "RedDrive", "BlueDrive", "WhiteDrive", "GlitchedDrive" }
const DAPPER_SLOTS = 6

type Counts = { [string]: number }

--- What was already there at the last report
export type Baseline = {
	Items: Counts,
	Stickers: Counts,
	Beequips: Counts,
	Shop: string?,
	ConsoleLine: string?,
}

const item_names: { [string]: string? } = {}
local baseline: Baseline?

--quests that disappeared from the active ones, they can't be given up
local active_quests: { [string]: boolean }?
local finished_quests: { string } = {}

const function get_item_name(key: string): string
	const cached = item_names[key]
	if cached then
		return cached
	end

	const ok, data = pcall(EggTypes.Get, key)
	const name = if ok and type(data) == "table" and type(data.DisplayName) == "string" then data.DisplayName else key
	item_names[key] = name
	return name
end

const function CountItems(data: Types.ClientStatCache): Counts
	const counts = {}
	for key, amount in data.Eggs do
		if type(amount) == "number" and not table.find(DRIVES, key) then
			const name = get_item_name(key)
			counts[name] = (counts[name] or 0) + amount
		end
	end
	return counts
end

const function count_stickers(data: Types.ClientStatCache): Counts
	const counts = {}
	for _, list in { data.Stickers.Book, data.Stickers.Inbox } do
		for _, entry in list do
			--the copy keeps the table of the game unchanged
			const file = StickerFile.FromData(table.clone(entry))
			const name = file:GetTypeName()
			if name then
				counts[name] = (counts[name] or 0) + 1
			end
		end
	end
	return counts
end

--equipped beequips are somewhere inside of the bees
const function find_beequips(value: any, counts: Counts, depth: number)
	if type(value) ~= "table" or depth == 0 then
		return
	end

	if type(value.T) == "string" and value.Q ~= nil and value.S ~= nil then
		counts[value.T] = (counts[value.T] or 0) + 1
		return
	end

	for _, child in value do
		find_beequips(child, counts, depth - 1)
	end
end

const function count_beequips(data: any): Counts
	const counts = {}
	find_beequips(data.Beequips, counts, 4)
	find_beequips(data.Honeycomb, counts, 7)
	return counts
end

const function get_shop(): (string?, { string })
	const now = workspace:GetServerTimeNow()
	const versions, lines = {}, {}

	for slot = 1, DAPPER_SLOTS do
		const offer = ShopOffers[`Dapper Bundle {slot}`]
		const pack = if offer and offer.Packs then offer.Packs[1] else nil

		if pack and pack.Type and offer.NextUpdate and offer.NextUpdate > now then
			const prices = {}
			for _, cost in offer.Cost or {} do
				const name = if cost.Category == "Honey" then "Honey" else get_item_name(tostring(cost.Type))
				table.insert(prices, `{Format.FormatNum(cost.Amount or 0)} {name}`)
			end

			table.insert(versions, `{slot}:{offer.Version}`)
			table.insert(lines, `{pack.Type}: {table.concat(prices, ", ")} (<t:{math.floor(offer.NextUpdate)}:R>)`)
		end
	end

	return if #versions > 0 then table.concat(versions, " ") else nil, lines
end

const function get_console(last: string?): { string }
	const console = State.Console
	-- stylua: ignore
	if not console then return {} end

	const lines = console.GetLines()
	const index = if last then table.find(lines, last) else nil
	return if index then table.move(lines, index + 1, #lines, 1, {}) else lines
end

const function get_nectars(): { string }
	const lines = {}
	const now = workspace:GetServerTimeNow()

	for _, name in Nectars do
		const tile = Remotes.GetBuffTile(`{name} Nectar`)
		if tile then
			const left = tile.TimerStart + tile.TimerDur - now
			if left > 0 and left < math.huge then
				table.insert(lines, `{name}: {Format.FormatTime(left)}`)
			end
		end
	end
	return lines
end

const function get_drives(data: Types.ClientStatCache): { string }
	const lines = {}
	for _, key in DRIVES do
		table.insert(lines, `{get_item_name(key)}: {data.Eggs[key] or 0}`)
	end
	return lines
end

--- Has to run more often than the reports to not miss a quest that comes back
const function UpdateQuests()
	const now = {}
	for _, quest in Remotes.Cache().Quests.Active do
		now[quest.Name] = true
	end

	for name in active_quests or {} do
		if not now[name] then
			const quest = Remotes.QuestData[name]
			const title = if quest then quest.DisplayName else nil
			table.insert(finished_quests, if type(title) == "string" then title else name)
		end
	end
	active_quests = now
end

--- Keeps the old amounts if the game changed something, then nothing counts as new
const function count(old: Counts?, get: (data: any) -> Counts, enabled: boolean): Counts
	-- stylua: ignore
	if not enabled then return {} end

	const ok, counts = pcall(get, Remotes.Cache())
	if ok then
		return counts
	end

	warn("Webhook:", counts)
	return old or {}
end

const function create_baseline(): Baseline
	const last = baseline
	const lines = get_console(nil)

	return {
		Items = count(if last then last.Items else nil, CountItems, true),
		Stickers = count(if last then last.Stickers else nil, count_stickers, StateConfig.webhook_stickers),
		Beequips = count(if last then last.Beequips else nil, count_beequips, StateConfig.webhook_beequips),
		Shop = if last then last.Shop else nil,
		ConsoleLine = lines[#lines],
	}
end

--- Forgets what happened before, new things count from now on
const function Reset()
	baseline = nil
	baseline = create_baseline()
	active_quests = nil
	finished_quests = {}
	UpdateQuests()
end

const function get_stat(name: string): string?
	const stat = Player.CoreStats:FindFirstChild(name)
	if stat and (stat:IsA("NumberValue") or stat:IsA("IntValue")) then
		return Format.FormatNum(stat.Value)
	end
	return nil
end

const function GetPlayerName(): string
	return if StateConfig.anonymous then "Hidden" else Player.Name
end

--- Returns the message, and a function to call after it was sent
const function Create(icon: string, is_test: boolean): (unknown, () -> ())
	const fields: { Payload.Field } = {}
	const function add(name: string, value: string?, wide: boolean?)
		if value and value ~= "" then
			table.insert(fields, { name = name, value = value, inline = not wide })
		end
	end

	--one broken part should not stop the others
	const function try(name: string, get: () -> { string })
		const ok, lines = pcall(get)
		if ok then
			add(name, Payload.List(lines), true)
		else
			warn(`Webhook: failed to get {name}: {lines}`)
		end
	end

	const data = Remotes.Cache()
	const old = baseline or create_baseline()
	const quests = #finished_quests

	const current = create_baseline()

	add("Server Uptime", Snapshot.Server)
	add("Session Honey", Snapshot.Gain)
	add("Honey per Hour", Snapshot.Rate)
	add("Honey Last Hour", Snapshot.Hour)

	if StateConfig.webhook_balloon then
		const balloon = data.HiveBalloon
		add("Hive Balloon Pollen", Format.FormatNum(if balloon then balloon.Pollen else 0))
	end

	if StateConfig.webhook_nectars then
		try("Nectars", get_nectars)
	end

	if StateConfig.webhook_planters then
		try("Planters", function()
			const lines = {}
			for _, planter in Remotes.GetPlanters() do
				table.insert(lines, GetPlanterText(planter))
			end
			return lines
		end)
	end

	if StateConfig.webhook_drives then
		try("Digital Bee Drives", function()
			return get_drives(data)
		end)
	end

	if StateConfig.webhook_quest_done then
		add("Quests Done", Payload.List(finished_quests), true)
	end

	if StateConfig.webhook_items then
		add("New Items", Payload.List(Payload.Gains(old.Items, current.Items)), true)
	end
	if StateConfig.webhook_stickers then
		add("New Stickers", Payload.List(Payload.Gains(old.Stickers, current.Stickers)), true)
	end
	if StateConfig.webhook_beequips then
		add("New Beequips", Payload.List(Payload.Gains(old.Beequips, current.Beequips)), true)
	end

	if StateConfig.webhook_dappershop then
		const shop_ok, shop, lines = pcall(get_shop)
		--only when there is something new to buy
		if shop_ok and shop and (is_test or shop ~= old.Shop) then
			current.Shop = shop
			add("Dapper Bear Shop", Payload.List(lines), true)
		end
	end

	if StateConfig.webhook_console then
		const lines = get_console(old.ConsoleLine)
		local text = table.concat(lines, "\n")
		if #text > 1000 then
			text = `...{string.sub(text, -990)}`
		end

		--the dots can be in the middle of a letter
		text = if utf8.len(text) then text else string.gsub(text, "[\128-\255]", "?")
		add("Console", if StateConfig.anonymous then HideNames(text) else text, true)
	end

	const payload = Payload.Build({
		Player = GetPlayerName(),
		Extra = fields,
		Uptime = Snapshot.Uptime or "00:00:00",
		Honey = get_stat("Honey"),
		Pollen = get_stat("Pollen"),
		Capacity = get_stat("Capacity"),
		Field = State.FieldName,
		Timestamp = DateTime.now():ToIsoDate(),
		Icon = icon,
		Test = is_test,
	})

	return payload,
		function()
			baseline = current
			finished_quests = table.move(finished_quests, quests + 1, #finished_quests, 1, {})
		end
end

return {
	Reset = Reset,
	UpdateQuests = UpdateQuests,
	GetPlayerName = GetPlayerName,
	CountItems = CountItems,
	Create = Create,
}
