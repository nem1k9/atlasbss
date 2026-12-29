const Manager = require("@s/core/manager")
const Config = require("@s/core/config")
const StateConfig = Config.State

const Discard = require("@s/features/discard")
const UseBoostItem = require("@s/features/boost_items")

const DISCARD_SECONDS = 3
local next_discard = 0

--needs no walking, so it never stops the other tasks
Manager.Add("items", function()
	if StateConfig.toys_enabled then
		UseBoostItem()
	end

	if os.clock() >= next_discard then
		next_discard = os.clock() + DISCARD_SECONDS
		if not Discard.Sticker() then
			Discard.Beequip()
		end
	end
	return true
end)

const function refresh()
	const boosters = StateConfig.toys_enabled and StateConfig.boosters_enabled
	Manager.EnabledTasks.items = boosters or StateConfig.stacker_discard or StateConfig.bq_del or nil
end

refresh()
--23.toys uses the OnChange of the first two
for _, id in { "toys_enabled", "boosters_enabled", "stacker_discard", "bq_del" } do
	Config.Subscribe(id, refresh)
end

return nil
