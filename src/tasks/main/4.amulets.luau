const Manager = require("@s/core/manager")
const Config = require("@s/core/config")
const StateConfig = Config.State
const State = require("@s/state")
const Amulets = require("@s/features/amulets")

const SETTINGS = { "amulet_kb", "amulet_kb_old", "amulet_snail", "amulet_snail_old", "amulet_ant", "amulet_ant_old" }
--the popup has to finish opening first
const OPEN_SECONDS = 1

local open_since: number?

Manager.Add("amulets", function()
	if not Amulets.IsOpen() then
		open_since = nil
		return true
	end

	const now = os.clock()
	const since = open_since or now
	open_since = since
	if now - since >= OPEN_SECONDS then
		open_since = nil
		Amulets.Answer()
	end
	return true
end)

const function refresh()
	local enabled = false
	for _, id in SETTINGS do
		enabled = enabled or (StateConfig :: any)[id] == true
	end
	Manager.Cancel("amulets", enabled, State.Task1, "Cancelled", true)
end

refresh()
for _, id in SETTINGS do
	Config.OnChange(id, refresh)
end

return nil
