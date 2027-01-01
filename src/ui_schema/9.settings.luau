const UI = require("@s/ui_schema/builder")
const Utils = require("@s/library/utils")

return UI.Tab("Settings", Utils.SettingsIcon, {
	UI.Folder("Movement", {
		UI.Switch("Use Red Cannon", "cannon", false),
		UI.Switch("Use Jump Shortcuts", "jump_shortcuts", false, {
			Tooltip = "Only the jumps that your jump power is enough for are used, better boots open more of them",
		}),
		UI.Switch("Use Glider", "glider", false),
	}, { Enabled = true }),

	UI.Folder("Settings", {
		UI.Switch("Anonymous Mode", "anonymous", false, {
			Tooltip = "This hides names at hives and alerts (client side)",
		}),
		UI.Switch("Auto Rejoin", "auto_rejoin", false),
		UI.Label("Without a URL this runs atlas.luau from the workspace folder, or the last release", nil, {
			ShowIf = { Id = "auto_rejoin" },
		}),
		UI.TextBox("Script URL After Rejoining", "rejoin_url", nil, {
			Indent = true,
			Local = true, --it runs this script, so only the player can change it
			ShowIf = { Id = "auto_rejoin" },
		}),
		UI.Switch("Stuck Recovery", "stuck_recovery", false, {
			Tooltip = "Skips a task, then resets, when nothing was earned for a few minutes",
		}),
		UI.Switch("Enable Websocket", "enable_websocket", false, {
			Confirm = "This will disable graphs and live field updates when following other atlas players.",
			ConfirmOn = "Disable",
		}),
		UI.Button("Open Changelogs", "changelogs_open", { Local = true }),
	}, { Enabled_D = true }),

	UI.Folder("Private Server", {
		UI.Label("Joins without restarting Roblox. Auto Rejoin also uses this link"),
		UI.TextBox("Private Server Link", "private_server_link", nil, { Local = true }),
		UI.Button("Join Private Server", "private_server_join", { Local = true }),
	}, { Enabled_D = true }),

	UI.Folder("User Interface", {
		UI.Switch("Slider Text Boxes", "slider_text_boxes", false),
		UI.Switch("Mobile Toggle Button", "mobile_toggle", false),
		UI.Switch("Start Minimized", "start_minimized", false, { Indent = true, ShowIf = { Id = "mobile_toggle" } }),

		UI.TextBox("Window Title", "window_title", ""),
		UI.TextBox("Window Background (Image ID)", "window_background", ""),
		UI.TextBox("Window Scale (0.5 - 2)", "window_scale", 1, { Number = true }),
		UI.ColorPicker("Configure Color", "color", `#{Utils.OriginalColor:ToHex()}`),
	}, { Enabled_D = true }),

	UI.Folder("Anti Lag", {
		UI.Switch("Hide Tokens", "hide_tokens", false),
		UI.Switch("Only Hide Honey Tokens", "hide_honey_tokens", false, { Indent = true }),

		UI.Switch("Hide Particles", "hide_particles", false),
		UI.Dropdown("Hidden Particles", "hide_particles_bl", {
			"Precise Targets",
			"Flames",
			"Combo Coconuts",
			"Coconuts",
			"Lobs",
			"Bubbles",
			"Showers",
			"Star Saw",
			"Petals",
			"Fuzz Bombs",
			"Triangulate",
		}, nil, { Multiple = true, Blacklist = true, Width = 250 }),

		UI.Switch("Hide Duped Tokens", "hide_duped_tokens", false),
		UI.Switch("Hide Blooms", "hide_blooms", false),
		UI.Switch("Hide Marks", "hide_marks", false),
		UI.Switch("Destroy Bees", "hide_bees", false),
		UI.Switch("Destroy Flowers", "hide_flowers", false),
		UI.Switch("Destroy Balloons", "hide_balloons", false),
		UI.Switch("Destroy Textures", "hide_textures", false, {
			Confirm = "Turn this off and rejoin to restore textures. Press again within 4 seconds to confirm.",
			ConfirmOn = "Enable",
		}),
		UI.Switch("Destroy Decorations", "hide_decorations", false, {
			Confirm = "Turn this off and rejoin to restore decorations. Press again within 4 seconds to confirm.",
			ConfirmOn = "Enable",
		}),
		UI.Switch("Hide Other Players", "hide_other_players", false),
		UI.Switch("Hide BSS UI", "hide_bss_ui", false),
		UI.Switch("Anti Lag", "hide_main", false),
		UI.Switch("Disable 3D Rendering", "disable_rendering", false, {
			Tooltip = "Only the menus are drawn, farming goes on. Saves the most GPU, turn it off to see the game again",
		}),
	}, { Right = true, Enabled_D = true }),
})
