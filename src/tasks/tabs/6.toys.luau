const Tasks = require("@s/core/tasks")
const GetUpdateEvent = require("@s/core/config").GetUpdateEvent
const State = require("@s/state")
const Field = require("@s/movement/field")
const CountBees = require("@s/remotes").StatTools.CountBees
const StateConfig = require("@s/core/config").State
const CheckUnlocks = require("@s/features/unlocks").Check
const Describe = require("@s/features/progression").Describe

const next_item = GetUpdateEvent("prog_next_item")
const needs = GetUpdateEvent("prog_reqs")

if not next_item or not needs then
	return false
end

Tasks.Add("progression_labels", function()
	while true do
		const item, reqs = Describe()
		next_item(item)
		needs(reqs)
		task.wait(5)
	end
end)

Tasks.Add("unlocks", function()
	while true do
		--the hive and quests need a moment after joining
		task.wait(10)

		--new bees open new fields and toys
		if CountBees() ~= State.Bees then
			Field.Load()
		end

		if StateConfig.unlocks_enabled then
			CheckUnlocks()
		end
	end
end)

return true
