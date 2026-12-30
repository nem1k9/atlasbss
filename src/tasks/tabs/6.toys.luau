const Tasks = require("@s/core/tasks")
const GetUpdateEvent = require("@s/core/config").GetUpdateEvent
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

return true
