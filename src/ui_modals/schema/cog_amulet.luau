const Types = require("@s/types")
const UI = require("@s/ui_schema/builder")
const Stats = require("@s/features/cog_amulet").Stats

const folders: { Types.SchemaFolder } = {}
for _, stat in Stats do
	table.insert(
		folders,
		UI.Folder(stat.Name, {
			UI.Slider(stat.Name, stat.ID, 0, 10, 0, { Scale = true }),
		})
	)
end

return UI.Tab("Cog Amulet", "", folders)
