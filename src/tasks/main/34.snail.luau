const Manager = require("@s/core/manager")
const QuestNote = require("@s/features/quest_note")
const Config = require("@s/core/config")
const StateConfig = Config.State
const State = require("@s/state")

const Remotes = require("@s/remotes")
const Field = require("@s/movement/field")
const Loot = require("@s/features/loot")
const QuestMobs = require("@s/features/quest_mobs")

const FIELD = "Stump Field"
const SPAWNER = "StumpSnail"

local training = false

--it has millions of health and keeps its damage, so this is a farming field and not a fight
Manager.Add("snail", function()
	if not Field.FieldNames[FIELD] or not StateConfig.snail and not QuestMobs.Wanted("Stump Snail") then
		training = false
		return true
	end

	const console = assert(State.Console)
	if not Remotes.IsMobReady(SPAWNER) then
		if training then
			training = false
			if Field.Find(State.Root.Position) == FIELD then
				console.Log("Killed the Stump Snail")
				Loot(FIELD, 40, 4)
				return false
			end
		end
		return true
	end

	if State.FieldName ~= FIELD or State.FarmingFieldName ~= FIELD then
		Field.Set(FIELD, true, true)
	end

	training = true
	QuestNote.Find({ "Mob" }, { "Stump Snail" })
	console.Status(true, "Training on the Stump Snail")
	return "farm"
end)

const function refresh()
	Manager.Cancel("snail", StateConfig.snail or QuestMobs.Possible(), State.Task1, "Cancelled", true)
end

refresh()
Config.OnChange("snail", refresh)
QuestMobs.OnToggle(refresh)

return nil
