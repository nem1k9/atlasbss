const Types = require("@s/types")
const UI = require("@s/ui_schema/builder")
const Groups = require("@s/utils/constants/amulets")

const folders: { Types.SchemaFolder } = {}

for _, group in Groups do
	const controls: { Types.SchemaItem? } = {
		if group.Tiers then UI.Slider("Min Tier (1 Bronze, 5 Supreme)", group.Prefix .. "_min_tier", 1, 5, 1) else nil,
		UI.Slider("Min Wanted Stats", group.Prefix .. "_min_stats", 1, 4, 1),
		UI.Dropdown("Wanted Stats", group.Prefix .. "_stats", group.Stats, nil, { Multiple = true }),
	}
	table.insert(folders, UI.Folder(group.Title, controls))
end

return UI.Tab("Amulets", "", folders)
