const UI = require("@s/ui_schema/builder")
const Field = require("@s/movement/field")
const Nectars = require("@s/utils/constants/planters/nectars")
const Unlocks = require("@s/utils/constants/unlocks")
const IsBeesmas = require("@s/remotes").IsBeesmas

return UI.Tab("Toys", "rbxassetid://10747361919", {
	UI.NavBar("Toys", {
		UI.Folder("Toys", {
			UI.Switch("Auto Toys", "toys_enabled", false),
			UI.Switch("Auto Honeystorm", "honeystorm", false),
			UI.Switch("Auto Wealth Clock", "wealth_clock", false),
			UI.Switch("Auto Sprout Summoner", "sprout_summoner", false),
			UI.Switch("Auto Meteor Shower", "meteor", false, { Cannon = true }),
		}, { Enabled = true }),

		UI.Folder("Dispensers", {
			UI.Switch("Auto Blueberry Dispenser", "dispenser_blueberry", false, { Group = true }),
			UI.Switch("Auto Honey Dispenser", "dispenser_honey", false, { Group = true }),
			UI.Switch("Auto Strawberry Dispenser", "dispenser_strawberry", false, { Group = true }),
			UI.Switch("Auto Treat Dispenser", "dispenser_treat", false, { Group = true }),
			UI.Switch("Auto Coconut Dispenser", "dispenser_coconut", false),
			UI.Switch("Auto Ant Pass Dispenser", "dispenser_antpass", false),
			UI.Switch("Auto Robo Pass Dispenser", "dispenser_robopass", false),
			UI.Switch("Auto Royal Jelly Dispenser", "dispenser_royaljelly", false, { Cannon = true }),
			UI.Switch("Auto Glue Dispenser", "dispenser_glue", false),
		}, { Right = true, Enabled_D = true }),

		UI.Folder("Beesmas", {
			UI.Switch("Auto Beesmas Feast", "beesmas_feast", false, { ShowIf = { Id = IsBeesmas } }),
			UI.Switch("Auto Candles", "candles", false),
			UI.Switch("Auto Gingerbread House", "gingerbread_house", false),
			UI.Switch("Auto Onett's Lid Art", "onett_lid_art", false),
			UI.Switch("Auto Samovar", "samovar", false),
			UI.Switch("Auto Stockings", "stockings", false),
			UI.Switch("Auto Snow Machine", "snow_machine", false),
			UI.Button("Check Gingerbread House", "check_gingerbread_house"),
		}, { Right = true }),

		UI.Folder("Memory Match", {
			UI.Switch("Auto Memory Match", "memorymatch_basic", false),
			UI.Switch("Auto Mega Memory Match", "memorymatch_mega", false),
			UI.Switch("Auto Night Memory Match", "memorymatch_night", false),
			UI.Switch("Auto Extreme Memory Match", "memorymatch_extreme", false),
			UI.Switch("Auto Winter Memory Match", "memorymatch_winter", false, { ShowIf = { Id = IsBeesmas } }),
			UI.Button("Configure Item Blacklist", "memorymatch_bl_open"),
		}),

		UI.Folder("Gummy Beacon", {
			UI.Switch("Auto Gummy Beacon", "gummy_beacon", false, {
				Tooltip = "Farms an allowed field during a Gummy Siege, before quests and winds",
			}),
			UI.Switch("Auto Activate", "gummy_beacon_activate", false, { Cannon = true }),
			UI.Dropdown("Allowed Fields", "gummy_beacon_fields_bl", nil, {}, {
				Field = true,
				Multiple = true,
				Blacklist = true,
				Values = Field.List,
			}),
		}, { Right = true }),
	}),
	UI.NavBar("Field Boosts", {
		UI.Folder("Boosters", {
			UI.Switch("Auto Boosters", "boosters_enabled", false),
			UI.Switch(
				"Require Field Booster",
				"boosters_required",
				false,
				{ Tooltip = "Requires a field booster before using any other boosters" }
			),
			UI.Dropdown(
				"Allowed Fields",
				"boosters_fields_bl",
				nil,
				{},
				{ Field = true, Multiple = true, Blacklist = true, Values = Field.List }
			),
			UI.Dropdown("Allowed Boosters", "boosters_allowed", {
				"Field Booster",
				"Blue Field Booster",
				"Red Field Booster",
				"Loaded Dice",
				"Smooth Dice",
				"Field Dice",
				"Glitter",
			}, nil, { Multiple = true }),

			UI.Switch("Farm Boosted Field", "boosters_farm", false, {
				Tooltip = "Farms an allowed field while it has more boost stacks than the chosen field",
			}),
			UI.Switch("Strong Boost Before Errands", "boosters_first", false, {
				Tooltip = "With 2 or more boost stacks, mobs, planters, toys, claims and quests wait until the boost ends",
			}),
			UI.Slider("Minimum Field Boost To Farm", "boosters_min", 1, 4, 1),
			UI.Slider("Wanted Field Boost", "boosters_wanted", 1, 4, 1),
			UI.Slider("Min Time Left To Roll Dice", "boosters_dice_time", 0, 120, 90),
		}, { Enabled = true }),

		UI.Folder("Wind Shrine", {
			UI.Switch("Auto Wind Shrine", "windshrine", false),
			UI.Switch("Farm Winds", "winds_farm", false),
			UI.Switch("Ignore Quests", "winds_ignore_quests", false, {
				Tooltip = "Farms fields with winds before doing quests",
				Indent = true,
				ShowIf = { Id = "winds_farm" },
			}),
			UI.Dropdown(
				"Allowed Fields",
				"winds_fields_bl",
				nil,
				{},
				{ Field = true, Multiple = true, Blacklist = true, Values = Field.List }
			),
			UI.TextBox("Item Name", "windshrine_item", "Gumdrops", { Width = 200 }),
			UI.TextBox("Amount", "windshrine_amount", 1, { Width = 200, Number = true }),
			UI.Button("Check Favour", "windshrine_check_favour"),
		}, { Right = true, Enabled_D = true }),
	}),
	UI.NavBar("Items", {
		UI.Folder("Stickers", {
			UI.Switch("Auto Sticker Stacker", "stacker", false),
			UI.Switch("Use Tickets If No Sticker", "stacker_tickets", false),
			UI.Button("Configure Stickers", "sticker_stacker_open"),

			UI.Switch("Auto Discard Stickers", "stacker_discard", false, {
				Confirm = "Permanently discard unplaced stickers selected in Configure Stickers (Discard)?",
			}),
			UI.Button("Configure Stickers (Discard)", "sticker_discard_open"),

			UI.Switch("Auto Sticker Printer", "printer", false),
			UI.Dropdown("Egg Types", "printer_eggs", {
				"Basic Egg",
				"Silver Egg",
				"Gold Egg",
				"Diamond Egg",
				"Mythic Egg",
				"Star Egg",
				"Gifted Silver Egg",
				"Gifted Gold Egg",
				"Gifted Diamond Egg",
				"Gifted Mythic Egg",
			}, nil, { Multiple = true }),
		}, { Enabled = true }),

		UI.Folder("Dapper Bear Shop", {
			UI.Switch("Auto Buy Beequips", "dapper", false),
			UI.Slider("Allowed Slots", "dapper_slots", 1, 6, 5, {
				Tooltip = "Only buys from the first slots of the shop, the last ones are the most expensive",
			}),
			UI.Button("Beequips To Buy", "bqs_buy_open"),

			UI.Switch("Auto Delete Beequips", "bq_del", false, {
				Confirm = "Permanently delete beequips selected in Configure Delete? The case and waxed ones are kept",
				ConfirmOn = "Enable",
			}),
			UI.Slider("Max Potential To Delete", "bq_del_max", 0, 5, 2, { Step = 0.5 }),
			UI.Button("Configure Delete", "bqs_del_open"),

			UI.Switch("Show Real Potential", "bq_real_pot", false),
			UI.Switch("Show Wax Predictor", "bq_wax_predictor", false),
		}, { Right = true, Enabled_D = true }),
	}),

	UI.NavBar("Crafting", {
		UI.Folder("Materials", {
			UI.Switch("Auto Materials", "materials", false),
			UI.Button("Configure Materials", "materials_open"),
		}, { Enabled = true }),

		UI.Folder("Nectar Condenser", {
			UI.Switch("Auto Nectar Condenser", "condenser", false),
			UI.Dropdown("Nectars", "condenser_nectars", Nectars, nil, { Multiple = true }),
		}, { Right = true, Enabled_D = true }),

		--todo auto blender
	}),

	UI.NavBar("Progression", {
		UI.Folder("Gear", {
			UI.Switch("Auto Progression", "prog", false, {
				Tooltip = "Buys and equips the gear and planters of the route with honey and any materials they need. Skips what is worse than what you own",
			}),
			UI.Dropdown("Route", "prog_route", { "Blue", "Red", "White", "Custom" }, "Blue"),
			UI.TextBox("Custom Route", "prog_custom", "", { Width = 200 }),
			UI.Label("Custom: names with commas between them, like: Honey Mask, Slots 30"),
			UI.Button("Copy Selected Route", "prog_copy"),
			UI.TextBox("Honey To Keep (like 500B)", "prog_keep", ""),
			UI.Switch("Don't Buy Hive Slots", "prog_skip_slots", false),
			UI.Switch("Craft Missing Materials", "prog_craft", false, {
				Tooltip = "Crafts what the next item of the route needs in the Blender, also the ingredients for it",
			}),
			UI.Space(10),

			UI.Label("Next: ?", "prog_next_item"),
			UI.Label("Needs: ?", "prog_reqs"),
		}, { Enabled = true }),

		UI.Folder("Turn On When Unlocked", {
			UI.Switch("Turn On New Features", "unlocks_enabled", false, {
				Tooltip = "Turns on what helps with farming once when your account unlocks it: movement, masks, bee abilities, boosters, planters and quick toys. Mobs, bosses, memory matches, sprouts and dispensers stay off because they take time away from farming. What you already had isn't changed, except Red Cannon, Glider and Jump Shortcuts",
			}),
			UI.Dropdown("Features", "unlocks_groups_bl", Unlocks.Groups, {}, {
				Multiple = true,
				Blacklist = true,
				Width = 200,
			}),
			UI.Button("Turn On Useful Features Now", "unlocks_all"),
			UI.Label("Planters: only the best 3 stay selected"),
		}, { Right = true, Enabled_D = true }),

		UI.Folder("Hive", {
			UI.Switch("Fill Empty Hive Slots", "prog_hive_fill", false, {
				Tooltip = "Buys and hatches Basic Eggs",
			}),
			UI.Switch("Royal Jelly On Weak Bees", "prog_hive_rj", false, {
				Tooltip = "Uses and buys Royal Jelly until no common or rare bee is left. Gifted and mutated bees, bees with beequips and hive combos are never changed",
			}),
			UI.Switch("Level Up Bees", "prog_hive_level", false, { Tooltip = "Buys and feeds treats, lowest bee first" }),
			UI.Slider("Target Level", "prog_hive_target", 2, 20, 10),
			UI.Label("Uses up to 10% of your honey at once and never what is in Honey To Keep"),
		}, { Right = true }),
	}),

	--todo pathfinding moon amulet
	--[[ UI.Folder("Auto Moon Amulet", {
		UI.Switch("Auto Moon Amulet", "moon_amulet", false, {
			Tooltip = "This will stop after finding an amulet to replace",
		}),
		UI.Button("Configure Amulet (Moon)", "moon_amulet_open"),
	}, { Right = true }), ]]

	--[[ UI.Folder("Auto Star Amulet", {
		UI.Switch(
			"Auto Star Amulet",
			"star_amulet",
			false,
			{ Cannon = true, Tooltip = "This will stop after finding an amulet to replace" }
		),
		UI.Switch("Roll Double Passive", "star_amulet_double", false),
		UI.Button("Configure Amulet (Star)", "star_amulet_open"),
		UI.Space(5),

		UI.Label("Available Rolls: 0?", "star_amulet_rolls"),
		UI.Button("Refresh Available Rolls", "star_amulet_refresh"),
	}, { Right = true }),

	UI.Folder("Hive", {
		UI.Button("Select Position (Bee)", "hive_bee_open"),
		UI.Switch("Auto Gifted Basic Bee", "hive_gifted_basic", false, { Bee = true }),
		UI.Switch("Purchase Basic Eggs", "hive_buy_eggs", false),
		UI.Slider("Amount To Purchase (Eggs)", "hive_eggs_amount", 5, 100, 10, { Step = 5 }),
		UI.Switch("Purchase Royal Jelly", "hive_buy_rj", false),
		UI.Slider("Amount To Purchase (RJ)", "hive_rj_amount", 10, 100, 100, { Step = 10 }),
		UI.Switch("Buy All At Once", "hive_buy_all", false),

		-- stylua: ignore
		UI.Label("Warning: Buying all at once using custom amounts that are not possible in the game (basic eggs >1) could be detected, use at your own risk"),
		UI.Space(10),

		UI.Switch("Auto Royal Jelly", "hive_rj", false, { Bee = true }),
		UI.Switch("Stop On Any Gifted", "hive_rj_stop_gifted", false),
		UI.Dropdown("Bee Types (RJ)", "hive_rj_bee_types", nil, nil, { Multiple = true }),
		UI.Dropdown("Stop On Bee Rarity", "hive_rj_rarity", {
			"Any Common",
			"Any Rare",
			"Any Epic",
			"Any Legendary",
			"Any Mythic",
		}, nil, { Multiple = true }),
		UI.Space(10),

		UI.Switch("Auto Mutations", "hive_mutations", false, { Bee = true }),
		UI.Switch("Use Neonberry", "hive_neonberry", false),
		UI.Dropdown("Feed Type", "hive_feed_type", { "Bitterberry", "Royal Jelly" }, "Bitterberry"),
		UI.Slider("Feed Amount", "hive_feed_amount", 1, 200, 50),
		UI.Dropdown("Bee Types", "hive_mutations_bee_types", nil, nil, { Multiple = true }),
		UI.Button("Configure Mutations", "hive_mutations_open"),
		UI.Space(10),

		UI.Switch("Auto Level Up Hive", "hive_lvl_up", false),
		UI.Switch("Auto Buy Treats", "hive_buy_treats", false),
		UI.Switch("Buy All At Once (Level)", "hive_lvl_up_buy_all", false),
		UI.Slider("Target Level", "hive_target_lvl", 2, 25, 10),

		UI.Label("Honey Needed: 0?", "hive_honey_needed"),
		UI.Button("Refresh Honey", "hive_refresh_honey"),
	}, { Right = true }), ]]
})
