const Types = require("@s/types")
const UI = require("@s/ui_schema/builder")
const Constants = require("@s/utils/constants/rbc")

const folders: { Types.SchemaFolder } = {}
for _, upgrade in Constants.Upgrades do
	table.insert(
		folders,
		UI.Folder(upgrade.Name, {
			UI.Slider(upgrade.Name, Constants.UpgradeID(upgrade.Name), 0, 10, 1, { Scale = true }),
		})
	)
end

return UI.Tab("RBC Upgrades", "", folders)
