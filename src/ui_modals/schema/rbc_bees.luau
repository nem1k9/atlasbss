const Types = require("@s/types")
const UI = require("@s/ui_schema/builder")
const Constants = require("@s/utils/constants/rbc")

const folders: { Types.SchemaFolder } = {}
for _, bee in Constants.Bees do
	table.insert(
		folders,
		UI.Folder(bee.Name, {
			UI.Slider(bee.Name .. " Bee", Constants.BeeID(bee.Name), 0, 10, if bee.Name == "Digital" then 10 else 0, {
				Scale = true,
			}),
		})
	)
end

return UI.Tab("RBC Bee Priority", "", folders)
