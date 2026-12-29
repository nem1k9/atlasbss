const Types = require("@s/types")
const Manager = require("@s/core/manager")
const QuestNote = require("@s/features/quest_note")

const Config = require("@s/core/config")
const StateConfig = Config.State

const State = require("@s/state")
const Context = State.Context

const Items = require("@s/listeners/state").Items
const Puffshrooms = Items.Puffshroom

const Puffs = require("@s/features/puffshrooms")
const PuffsToggle = require("@s/listeners/events/puffshrooms")
const RunService = require("@s/services").RunService

const Field = require("@s/movement/field")
const FieldAvailable = require("@s/features/field_available")
const Farm = require("@s/tasks").Farm

const PUFF_RANGE = 24
const REACH_SECONDS = 90

const LOOT_SECONDS = 15
const LOOT_START_SECONDS = 5
const LOOT_QUIET_SECONDS = 2

const function stopped(): boolean
	return Context.Cancelled == true or not State.Active or not StateConfig.autofarm
end

const function loot(field: string)
	const start = os.clock()
	local last_loot: number?

	while os.clock() - start < LOOT_SECONDS and RunService.Heartbeat:Wait() and not stopped() do
		const bucket = Items.Field[field]
		const looting = bucket ~= nil and next(bucket.ItemToken) ~= nil

		if looting then
			last_loot = os.clock()
		elseif os.clock() - (last_loot or start) > (if last_loot then LOOT_QUIET_SECONDS else LOOT_START_SECONDS) then
			break
		end

		Farm({
			Loot = true,
			ItemsOnly = looting,
			IgnoreFlower = looting,
		})
	end
end

const function farm_puffshroom(instance: Instance, data: Types.Puffshroom): boolean
	const field = data.Field
	Field.Set(field, true)

	const console = assert(State.Console)
	QuestNote.Set(Puffs.GetWanting(data))
	console.Status(true, `Farming Lvl {data.Level} {data.RarityName} Puffshroom in {field}`)

	const start = os.clock()
	local arrived = false

	while instance.Parent and RunService.Heartbeat:Wait() and not stopped() do
		if not FieldAvailable(field) then
			return false
		end

		arrived = arrived or Field.Find(State.Root.Position) == field
		if not arrived and os.clock() - start > REACH_SECONDS then
			console.Warn("Could not get to the puffshroom in", field)
			Puffs.Ignore(instance)
			return false
		end

		Farm({
			Origin = data.Pos,
			Range = PUFF_RANGE,
		})
	end

	if stopped() then
		return false
	end

	Puffs.AddBreak()
	loot(field)
	return not stopped()
end

Manager.Add("puffshrooms", function()
	if not next(Puffshrooms) then
		Manager.EnabledTasks.puffshrooms = nil
		return true
	end

	const instance, data, prio = Puffs.Pick()
	if not instance or not data then
		return true
	end

	Items.PuffshroomCurrentPrio = prio
	const ok = farm_puffshroom(instance, data)
	Items.PuffshroomCurrentPrio = nil
	return ok
end)

for _, id in
	{
		"puffs_enabled",
		"puffs_high_lvl_priority",
		"puffs_maintain",
		"puffs_min_lvl",
		"puffs_max_lvl",
		"puffs_min_time",
		"puffs_min_rarity",
		"puffs_fields_bl",
		"puffs_field_prio",
		"puffs_priority_fields",
		"puffs_hunt_rarity",
		"puffs_hunt_after",
	}
do
	Config.OnChange(id, PuffsToggle)
end

Config.Subscribe("quest_puffs", PuffsToggle)
Config.Subscribe("quest_enabled", PuffsToggle)

PuffsToggle()
return nil
