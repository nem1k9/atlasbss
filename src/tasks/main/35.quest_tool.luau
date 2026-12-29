const Manager = require("@s/core/manager")
const Config = require("@s/core/config")
const State = require("@s/state")
const Tool = require("@s/features/quest_actions/tool")

--separate from quest_actions because it farms, so everything that is more important than farming has to come first
Manager.Add("quest_tool", function()
	const result = Tool.Run()
	if not Tool.Active() then
		Manager.EnabledTasks.quest_tool = nil
	end
	return result
end)

const function refresh()
	Manager.Cancel("quest_tool", Tool.Active(), State.Task1, "Cancelled", true)
end

refresh()
Config.Subscribe("quest_enabled", refresh)
Config.Subscribe("quest_tools", refresh)

return nil
