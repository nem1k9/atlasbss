const Manager = require("@s/core/manager")
const QuestNote = require("@s/features/quest_note")
const Config = require("@s/core/config")
const Settings = Config.State
const State = require("@s/state")
const Field = require("@s/movement/field")
const Items = require("@s/listeners/state").Items
const Movement = require("@s/movement")
const Daily = require("@s/features/vicious_daily")
const Listeners = require("@s/core/listeners")
const Events = require("@s/remotes").Events
const Types = require("@s/types")
const QuestMobs = require("@s/features/quest_mobs")

const MAX_DEATHS = 3

type Target = { part: BasePart, field: string, dormant: boolean }
local last: Target?
local lootUntil = 0
local seeking: BasePart?
local started = 0
local fighting: { bee: BasePart, humanoid: Humanoid }?
const deaths = setmetatable({} :: { [BasePart]: number? }, { __mode = "k" })
const retryAt = setmetatable({} :: { [BasePart]: number? }, { __mode = "k" })

Listeners.Add(
	"viciousKills",
	Events.ServerMonsterEvent.OnClientEvent:Connect(function(data: Types.MonsterEventData)
		if
			data.Action ~= "Kill"
			or type(data.MonsterType) ~= "string"
			or not string.find(data.MonsterType, "Vicious Bee", 1, true)
		then
			return
		end
		if last and State.Root and Field.Find(State.Root.Position) == last.field then
			lootUntil = os.clock() + 6
		end
		Daily.Record()
	end)
)

const function target(part: Instance?, dormant: boolean): Target?
	if not part or not part.Parent or not part:IsA("BasePart") then
		return nil
	end
	if (retryAt[part] or 0) > os.clock() then
		return nil
	end
	const field = Field.Find(part.Position)
	if not field then
		return nil
	end
	return { part = part, field = field, dormant = dormant }
end

const function choose(): Target?
	const daily = Settings.vicious_daily and Daily.Claimed()
	const v = Items.Vicious
	const quest = QuestMobs.Wanted("Vicious Bee")
	if v then
		if not v.Instance.Parent or (deaths[v.Root] or 0) >= MAX_DEATHS then
			return nil
		end
		-- A quest counts every bee, so the filters only apply without one.
		if quest or v.Gifted and QuestMobs.Wanted("Gifted Vicious Bee") then
			return target(v.Root, false)
		end
		if
			not Settings.vicious
			or v.Lvl < Settings.vicious_min
			or v.Lvl > Settings.vicious_max
			or (Settings.vicious_gifted and not v.Gifted)
			or (daily and not (v.Gifted and Settings.vicious_ignore))
		then
			return nil
		end
		return target(v.Root, false)
	end
	-- Thorns do not expose level or gifted status until activation.
	if
		not quest
		and not QuestMobs.Wanted("Gifted Vicious Bee")
		and (not Settings.vicious or daily and not Settings.vicious_ignore)
	then
		return nil
	end
	const particles = workspace:FindFirstChild("Particles")
	const thorns = particles and particles:FindFirstChild("WTs")
	return target(thorns and thorns:FindFirstChild("WaitingThorn"), true)
end

Manager.Add("huntvicious", function(context)
	const now = os.clock()
	const loot = last
	if loot and now < lootUntil and Field.Find(State.Root.Position) == loot.field then
		Field.Set(loot.field)
		context.Loot = true
		context.IgnoreFlower = true
		context.IgnoreConvert = true
		context.IgnoreSprinklers = true
		context.IgnoreMats = true
		return "farm"
	end
	lootUntil = 0
	-- The respawn brings a new humanoid, so we died during the last fight.
	const fight = fighting
	if fight and fight.humanoid ~= State.Humanoid then
		const times = (deaths[fight.bee] or 0) + 1
		deaths[fight.bee] = times
		if times == MAX_DEATHS then
			assert(State.Console).Warn("Died to Vicious Bee too many times, ignoring it")
		end
	end
	fighting = nil
	const bee = choose()
	last = bee
	if not bee then
		seeking = nil
		return true
	end
	if bee.dormant or Field.Find(State.Root.Position) ~= bee.field then
		if seeking ~= bee.part then
			seeking, started = bee.part, now
		elseif now - started > 30 then
			retryAt[bee.part] = now + 45
			seeking, last = nil, nil
			return true
		end
	else
		seeking = nil
	end

	if not bee.dormant then
		fighting = { bee = bee.part, humanoid = State.Humanoid }
	end
	Field.Set(bee.field)
	const console = assert(State.Console)
	QuestNote.Find({ "Mob" }, { "Vicious Bee", "Gifted Vicious Bee" })
	console.Status(true, if bee.dormant then "Waking" else "Fighting", "Vicious Bee in", bee.field)
	context.IgnoreConvert = true
	context.IgnoreSprinklers = true
	context.IgnoreMats = true
	context.IgnoreMask = true
	context.Origin = bee.part.Position
	context.Range = if bee.dormant then 10 else 30
	if bee.dormant and Field.Find(State.Root.Position) == bee.field then
		Movement.FarmParticle(bee.part.Position, 4)
		return false
	end
	return "farm"
end, nil, { "Passive" })

const function refresh()
	const enabled = Settings.vicious or QuestMobs.Possible()
	if not enabled then
		last, seeking, lootUntil = nil, nil, 0
	end
	Manager.Cancel("huntvicious", enabled, State.Task1, "Cancelled", true)
end

Config.Subscribe("vicious", refresh)
QuestMobs.OnToggle(refresh)
refresh()
return nil
