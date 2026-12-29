const UI = require("@s/ui_schema/builder")
const Rewards = require("@s/utils/constants/planters/monthly_rewards")

--the ones with their own settings in the planters tab
const SKIP: { [string]: boolean? } = { ["Swirled Wax"] = true, ["Caustic Wax"] = true }

const names: { string } = {}
for _, reward in Rewards do
	if not SKIP[reward.Name] and not table.find(names, reward.Name) then
		table.insert(names, reward.Name)
	end
end
table.sort(names)

return UI.Tab("Monthly Planter Rewards", "", {
	UI.Folder("Other Rewards", {
		UI.Dropdown("Other Rewards", "planters_rewards_other", names, nil, { Multiple = true, Width = 250 }),
	}),
}, "planters_rewards_open")
