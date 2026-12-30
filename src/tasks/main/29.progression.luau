const Manager = require("@s/core/manager")
const Config = require("@s/core/config")
const StateConfig = Config.State

const State = require("@s/state")
const Progression = require("@s/features/progression")

const CHECK_INTERVAL = 5
local next_check = 0

Manager.Add("progression", function()
	if os.clock() < next_check then
		return true
	end
	next_check = os.clock() + CHECK_INTERVAL

	const target = Progression.Next()
	if not target or not target.Ready then
		return true
	end

	Progression.Buy(target.Step)
	next_check = 0
	return false
end, nil, { "Passive" })

const function refresh()
	next_check = 0
	Manager.Cancel("progression", StateConfig.prog, State.Task1, "Cancelled", true)
end

refresh()
for _, id in { "prog", "prog_route", "prog_custom", "prog_keep", "prog_skip_slots" } do
	Config.Subscribe(id, refresh)
end

return nil
