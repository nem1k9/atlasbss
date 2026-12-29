const Types = require("@s/types")
const Manager = require("@s/core/manager")
const QuestNote = require("@s/features/quest_note")
const Config = require("@s/core/config")
const StateConfig = Config.State

const State = require("@s/state")
const Context = State.Context

const Services = require("@s/services")
const RunService = Services.RunService
const Player = Services.LocalPlayer
const WaitWhile = Services.WaitWhile

const WindyMobs = require("@s/listeners/state").Items.WindyMob
const Field = require("@s/movement/field")
const FieldAvailable = require("@s/features/field_available")
const Loot = require("@s/features/loot")
const Farm = require("@s/tasks").Farm
const Windy = require("@s/features/windy")
const QuestWanted = require("@s/features/quests").State.Wanted

const FIGHT_RANGE = 30
const LOOT_SECONDS = 20
const LOOT_QUIET_SECONDS = 2
const MAX_DEATHS = 3
--it only turns into a monster after someone gets close
const WAKE_SECONDS = 60

type Target = {
	Level: number?,
	Field: string,
	Position: Vector3,
}

const deaths: { [Instance]: number? } = setmetatable({}, { __mode = "k" }) :: any
const ignored: { [Instance]: boolean? } = setmetatable({}, { __mode = "k" }) :: any

const function limit_reached(): boolean
	return StateConfig.windy_degrade and Windy.DailyKills() >= StateConfig.windy_max_kills
end

--- The bee that flies around, its position is used if the monster isn't in a field
const function find_flying(): BasePart?
	for bee in WindyMobs do
		if bee:IsA("BasePart") and bee.Parent then
			return bee
		end
	end
	return nil
end

--- Returns nil if it's gone, moving between fields or not allowed by the settings
const function get_target(bee: Instance): Target?
	if not bee.Parent or ignored[bee] or (deaths[bee] or 0) >= MAX_DEATHS or limit_reached() then
		return nil
	end

	local level: number?
	local root: Instance? = bee

	if bee:IsA("Model") then
		const parsed = tonumber(string.match(bee.Name, "%d+")) or 1
		if parsed < StateConfig.windy_min or parsed > StateConfig.windy_max then
			return nil
		end

		level = parsed
		root = bee:FindFirstChild("HumanoidRootPart")
	end

	for _, part in { root or false, find_flying() or false } do
		if typeof(part) == "Instance" and part:IsA("BasePart") then
			const pos = part.Position
			const field = Field.Find(pos)

			if field then
				return if FieldAvailable(field) then { Level = level, Field = field, Position = pos } else nil
			end
		end
	end

	return nil
end

const function find_nearest(): (Instance?, Target?)
	const start_pos = State.Root.Position
	local has_monster = false

	for bee in WindyMobs do
		if bee:IsA("Model") and bee.Parent then
			has_monster = true
			break
		end
	end

	local nearest: Instance?
	local nearest_target: Target?
	local nearestd = math.huge

	for bee in WindyMobs do
		--the level is only known for monsters
		if has_monster and not bee:IsA("Model") then
			continue
		end

		const target = get_target(bee)
		if target then
			const distance = (target.Position - start_pos).Magnitude

			if distance < nearestd then
				nearest, nearest_target, nearestd = bee, target, distance
			end
		end
	end

	return nearest, nearest_target
end

const function monster_appeared(): boolean
	for bee in WindyMobs do
		if bee:IsA("Model") then
			return true
		end
	end
	return false
end

const function stopped(): boolean
	return Context.Cancelled == true or not State.Active or not StateConfig.autofarm
end

const function fight(bee: Instance, target: Target)
	const field = target.Field
	const kills = Windy.Kills()
	const asleep = target.Level == nil
	const name = if target.Level then `Windy Bee (Lvl {target.Level})` else "Windy Bee"

	const console = assert(State.Console)
	QuestNote.Find({ "Mob" }, { "Windy Bee" })
	console.Status(nil, if asleep then "Going to" else "Killing", name, "in", field)
	Field.Set(field)

	local arrived: number?
	local current: Target? = target

	while current and current.Field == field and Windy.Kills() == kills do
		if asleep then
			if monster_appeared() then
				return
			end

			if Field.Find(State.Root.Position) == field then
				const start = arrived or os.clock()
				arrived = start

				if os.clock() - start > WAKE_SECONDS then
					ignored[bee] = true
					return
				end
			end
		end

		Farm({
			Origin = current.Position,
			Range = FIGHT_RANGE,
			IgnoreConvert = true,
			IgnoreSprinklers = true,
			IgnoreMats = true,
		})
		RunService.Heartbeat:Wait()

		if State.Humanoid.Health <= 0 then
			const times = (deaths[bee] or 0) + 1
			deaths[bee] = times

			if times >= MAX_DEATHS then
				console.Warn("Died to Windy Bee too many times, ignoring it")
			end

			Player.CharacterAdded:Wait()
			task.wait(1)
			return
		end

		if stopped() then
			return
		end

		current = get_target(bee)
	end

	if asleep then
		return
	end

	--the kill event can come after the model is gone
	WaitWhile(function()
		return not stopped() and Windy.Kills() == kills
	end, 1)

	if not stopped() and Windy.Kills() > kills then
		console.Log("Killed", name, "in", field)
		Loot(field, LOOT_SECONDS, LOOT_QUIET_SECONDS)
	end
end

Manager.Add("windy", function()
	if not next(WindyMobs) or not StateConfig.windy and not QuestWanted.Windy then
		Manager.EnabledTasks.windy = nil
		return true
	end

	const bee, target = find_nearest()
	if not bee or not target then
		return true
	end

	fight(bee, target)
	return false
end, nil, { "Passive" })

const function refresh()
	const enabled = StateConfig.windy or QuestWanted.Windy == true
	Manager.Cancel("windy", enabled and next(WindyMobs) ~= nil, State.Task1, "Cancelled", true)
end

refresh()
for _, id in { "windy", "windy_min", "windy_max", "windy_degrade", "windy_max_kills" } do
	Config.OnChange(id, refresh)
end

return nil
