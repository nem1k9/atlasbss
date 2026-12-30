const State = require("@s/state")
const Config = require("@s/core/config")
const StateConfig = Config.State

const Core = require("@s/integrations/website/core")
const Extras = require("@s/integrations/website/extras")
const Report = require("@s/integrations/webhook_report")
const HiveCells = require("@s/features/quest_actions/core").Cells
const History = require("@s/library/features/console/history")

const Remotes = require("@s/remotes")
const Snapshot = require("@s/features/session_stats")
const Quests = require("@s/features/quests")
const HideNames = require("@s/features/anonymous").Hide
const Field = require("@s/movement/field")
const Nectars = require("@s/utils/constants/planters/nectars")
const Harvesting = require("@s/features/planters/harvest")
const PlanterTimer = require("@s/features/planters/timer")

const Services = require("@s/services")
const Player = Services.LocalPlayer
const Players = Services.Players
const Lighting = game:GetService("Lighting")

const BOSS_TIMERS = { "timer_beetle", "timer_tunnel", "timer_snail", "timer_crab", "timer_commando" }
const MAX_BUFFS = 40
--the game sends its times again and again with small differences
const ROUND_SECONDS = 5

const Number = Core.Number
local first_items: { [string]: number }?

const function text(value: unknown): string
	const clean = Core.Text(value)
	return if StateConfig.anonymous then HideNames(clean) else clean
end

const function get_stat(name: string): number?
	const stat = Player.CoreStats:FindFirstChild(name)
	return if stat and (stat:IsA("NumberValue") or stat:IsA("IntValue")) then Number(stat.Value) else nil
end

const function round_time(time: number): number
	return math.round(time / ROUND_SECONDS) * ROUND_SECONDS
end

const function get_buffs(now: number): ({ any }, { any })
	const buffs, nectars = {}, {}
	for name, tile in Remotes.GetBuffTiles() do
		const start, duration = Number(tile.TimerStart), Number(tile.TimerDur)
		if type(name) ~= "string" or not start or not duration or start + duration <= now then
			continue
		end

		const nectar = string.match(name, "^(%a+) Nectar$")
		const ends = math.round(start + duration)
		if nectar and table.find(Nectars, nectar) then
			table.insert(nectars, { n = nectar, e = ends })
		else
			table.insert(buffs, { n = name, c = Number(tile.Combo) or 1, e = ends })
		end
	end

	table.sort(buffs, function(a, b)
		return a.e < b.e
	end)
	table.sort(nectars, function(a, b)
		return a.n < b.n
	end)
	return table.move(buffs, 1, math.min(#buffs, MAX_BUFFS), 1, {}), nectars
end

const function get_bosses(): { any }
	const bosses = {}
	for _, id in BOSS_TIMERS do
		const get_text = Config.GetEvents(id).GetText
		const name, status = string.match(if get_text then get_text() else "", "^(.-): (.+)$")
		if name and status ~= "Unavailable" then
			table.insert(bosses, { n = name, s = status })
		end
	end
	return bosses
end

--- One broken part should not stop the others, they can break with an update of the game
const failed: { [string]: boolean? } = {}
const function try(name: string, get: () -> any): any
	const ok, result = pcall(get)
	if ok then
		return result
	end
	if not failed[name] then
		failed[name] = true
		warn(`Website: failed to get {name}: {result}`)
	end
	return nil
end

--- Changes all the time
const function Live(task_seconds: { [string]: number }): { [string]: unknown }
	const now = workspace:GetServerTimeNow()
	const task = State.Task1
	const live: { [string]: unknown } = {
		honey = get_stat("Honey"),
		pollen = get_stat("Pollen"),
		capacity = get_stat("Capacity"),

		farming = StateConfig.autofarm == true,
		field = State.FieldName,
		task = if task then task.Name else nil,
		status = text(History.GetStatus() or ""),

		uptime = Snapshot.Uptime,
		server = Snapshot.Server,
		gain = Snapshot.Gain,
		rate = Snapshot.Rate,
		hour = Snapshot.Hour,

		clock = Number(Lighting.ClockTime),
		players = #Players:GetPlayers(),
		tasks = task_seconds,
	}

	try("buffs", function()
		live.buffs, live.nectars = get_buffs(now)
		return nil
	end)
	live.bosses = try("bosses", get_bosses)
	live.balloon = try("balloon", function()
		const balloon = Remotes.Cache().HiveBalloon
		return if balloon then Number(balloon.Pollen) else nil
	end)
	return live
end

const function get_planters(): { any }
	const now = workspace:GetServerTimeNow()
	const planters = {}
	for _, planter in Remotes.GetPlanters() do
		const left = PlanterTimer.TimeLeft(planter)
		table.insert(planters, {
			n = Harvesting.GetName(planter),
			f = Field.Find(planter.Pos) or "",
			p = math.floor((Number(planter.GrowthPercent) or 0) * 1000) / 10,
			e = if left then round_time(now + left) else nil,
		})
	end
	return planters
end

const function get_quests(): { any }
	return Core.GroupQuests(Quests.Report(true), text)
end

const function get_toys(): { any }
	const toys = {}
	const now = workspace:GetServerTimeNow()
	for name, used in Remotes.Cache().ToyTimes do
		const toy = workspace.Toys:FindFirstChild(name)
		const cooldown = if toy then toy:FindFirstChild("Cooldown") else nil
		const seconds = if cooldown and cooldown:IsA("ValueBase") then Number((cooldown :: any).Value) else nil

		if type(used) == "number" and seconds and used + seconds > now then
			table.insert(toys, { n = name, e = math.round(used + seconds) })
		end
	end
	table.sort(toys, function(a, b)
		return a.n < b.n
	end)
	return toys
end

--- Changes sometimes, so it is only looked at every few pushes
const function Slow(): { [string]: unknown }
	const data = Remotes.Cache() :: any
	const items = try("items", function()
		return Report.CountItems(data)
	end)
	if items and not first_items then
		first_items = items
	end

	return {
		planters = try("planters", get_planters),
		quests = try("quests", get_quests),
		toys = try("toys", get_toys),
		hive = try("hive", function()
			return { cells = Core.Hive(HiveCells(data.Honeycomb) :: any), slots = Number(data.UnlockedCells) or 0 }
		end),
		items = items,
		gains = if items and first_items then Core.Changes(first_items, items) else nil,
		amulets = try("amulets", function()
			return Extras.GetAmulets(data)
		end),
		blender = try("blender", function()
			--false because nothing would keep the old one on the website
			return Extras.GetBlender(data) or false
		end),
		dapper = try("dapper", function()
			return Extras.GetDapper(data)
		end),
		stickers = try("stickers", function()
			return Extras.GetStickers(data)
		end),
		index = try("index", Extras.GetIndex),
		beequips = try("beequips", function()
			return Extras.GetBeequips(data)
		end),
		icons = try("icons", function()
			return Extras.GetIcons(data)
		end),
		--how many tickets were bought sets the price of the next one
		tickets = try("tickets", function()
			return Number(data.Totals.Purchases.Eggs.Ticket) or 0
		end),
	}
end

const function Logs(after: number): ({ any }, number)
	const logs = {}
	local last = after
	for _, entry in History.Since(after) do
		last = entry.Number
		table.insert(logs, { t = entry.Time, n = entry.Number, l = entry.Level, s = text(entry.Text) })
	end
	return logs, last
end

return {
	Live = Live,
	Slow = Slow,
	Logs = Logs,
	ActiveBuffs = Extras.ActiveBuffs,
	GetPlayerName = Report.GetPlayerName,
}
