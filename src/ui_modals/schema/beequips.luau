const UI = require("@s/ui_schema/builder")

return UI.Tab("Beequips", "", {
	UI.Folder("Beequips", {
		UI.Dropdown("Beequips To Buy", "buy_beequips", {}, nil, { Multiple = true }),
		UI.Dropdown("Beequips To Delete", "delete_beequips", {}, nil, { Multiple = true }),
	}),
})
