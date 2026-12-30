const UI = require("@s/ui_schema/builder")

return UI.Tab("Webhook", "rbxassetid://10723426722", {
	UI.Folder("Webhook", {
		UI.Switch("Enable Webhook", "webhook", false),
		UI.TextBox("Webhook URL", "webhook_url", "", { Local = true }), --todo add guide with images on how to get webhook url
		UI.Slider("Webhook Interval (minutes)", "webhook_interval", 1, 60, 5),
		UI.Button("Send Test", "webhook_test"),
	}, { Enabled = true }),

	UI.Folder("Webhook Settings", {
		UI.Switch("Send Balloon Pollen", "webhook_balloon", false),
		UI.Switch("Send Nectars", "webhook_nectars", false),
		UI.Switch("Send Planters", "webhook_planters", false),
		UI.Switch("Send Items", "webhook_items", false),
		UI.Switch("Send Console", "webhook_console", false),
		UI.Switch("Send Quest Done", "webhook_quest_done", false),
		UI.Switch("Send Stickers", "webhook_stickers", false),
		UI.Switch("Send Beequips", "webhook_beequips", false),
		UI.Switch("Send Digital Bee Drives", "webhook_drives", false),
		UI.Switch("Send Dapper Bear Shop", "webhook_dappershop", false),
		UI.Switch("Send Disconnect", "webhook_disconnect", false),
		UI.TextBox("Disconnect Ping ID", "webhook_disconnect_id", "", {
			Indent = true,
			Local = true,
			ShowIf = { Id = "webhook_disconnect" },
		}),
	}, { Right = true, Enabled_D = true }),

	UI.Folder("Graph Settings", {
		UI.Switch("Enabled", "webhook_graph", false),
		UI.TextBox("Webhook URL", "webhook_graph_url", "", { Local = true }),
		UI.Label("Uses the URL above if this is empty"),
		UI.Button("Send Test (Graph)", "webhook_graph_test"),
	}),

	UI.Folder("Website Dashboard", {
		UI.Switch("Enable Website", "website", false, {
			Tooltip = "Shows honey, the hive, planters, quests and logs on a website",
		}),
		UI.Switch("Allow Control", "website_control", false, {
			Indent = true,
			Tooltip = "Whoever has the link can also change settings",
			ShowIf = { Id = "website" },
		}),
		UI.Button("Copy Link", "website_copy"),
		UI.TextBox("Key", "website_key", "", { Local = true }),
		UI.Label("Use the same key on another device to see both on one page"),
		UI.Button("New Key", "website_new_key", { Confirm = "The old link will stop working" }),
	}, { Local = true, Enabled = true }),

	UI.Folder("Dashboard", {
		UI.Switch("Enable Dashboard", "dashboard", false),
		UI.TextBox("API Key", "dashboard_key", ""),
		UI.Button("Copy Link", "dashboard_copy"),
	}, { Local = true }),
})
