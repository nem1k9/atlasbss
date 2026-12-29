const Types = require("@s/types")
const UI = require("@s/ui_schema/builder")
const Materials = require("@s/features/rbc_materials")

const folders: { Types.SchemaFolder } = {}
for _, material in Materials.List do
	table.insert(
		folders,
		UI.Folder(material.Name, {
			UI.Switch(material.Name, material.ID, false),
			UI.Slider("Minimum Round", material.ID .. "_round", 1, 25, Materials.DefaultRound, {
				Scale = true,
				Indent = true,
				ShowIf = { Id = material.ID },
			}),
		})
	)
end

return UI.Tab("RBC Materials", "", folders)
