const UI = require("@s/ui_schema/builder")
const Field = require("@s/movement/field")
const QuestPlanters = require("@s/utils/constants/planters/quest_planters")
const QuestNpcs = require("@s/utils/constants/quest_npcs")

const xmas_toggles = {}
for i, npc in QuestNpcs.List do
	xmas_toggles[i] = UI.Switch(`Do {npc.Name}`, `quest_xmas_{npc.Key}`, false)
end

return UI.Tab("Quests", "rbxassetid://10709781824", {
	UI.NavBar("Quests", {
		UI.Folder("Quests", {
			UI.Switch("Auto Complete Quests", "quest_enabled", false),
			UI.Dropdown("Auto Claim Quests", "quest_claim", QuestNpcs.Names, nil, { Multiple = true }),
			UI.Button("Check Quests", "quest_check"),
		}, { Enabled = true }),

		UI.Folder("Quest Settings", {
			UI.Dropdown("Best Blue Field", "quest_best_blue_field", nil, "Auto", {
				Field = true,
				Start = "Auto",
				Width = 250,
				Values = Field.ListBlue,
			}),
			UI.Dropdown("Best Red Field", "quest_best_red_field", nil, "Auto", {
				Field = true,
				Start = "Auto",
				Width = 250,
				Values = Field.ListRed,
			}),
			UI.Dropdown("Best White Field", "quest_best_white_field", nil, "Auto", {
				Field = true,
				Start = "Auto",
				Width = 250,
				Values = Field.ListWhite,
			}),

			UI.Dropdown("Goo Method", "quest_goo_method", {
				"Passive",
				"Gumdrops",
			}, "Gumdrops"),

			UI.Switch("Farm Pollen And Honey", "quest_pollen", false),
			UI.Switch("Farm Goo", "quest_goo", false),
			UI.Switch("Farm Mobs", "quest_mobs", false),
			UI.Switch(
				"Farm Ants",
				"quest_ants",
				false,
				{ Tooltip = "This uses the settings in Combat > Ant Challenge" }
			),
			UI.Switch("Farm Tokens And Items", "quest_tokens", false),
			UI.Switch("Farm Rage Tokens", "quest_rage_tokens", false),
			UI.Switch("Farm Puffshrooms", "quest_puffs", false),
			UI.Switch("Farm Sprouts", "quest_sprouts", false),
			UI.Switch("Farm Lobs", "quest_lobs", false),
			UI.Switch("Farm Flames", "quest_flames", false),
			UI.Switch("Do Stick Bug Challenge", "quest_stickbug_challenge", false, {
				Tooltip = "Uses the free entry and joins other challenges. Never pays with tickets",
			}),
			UI.Switch("Chase Fireflies", "quest_fireflies", false),
			UI.Switch("Do Rune Anomalies", "quest_runes", false),

			UI.Switch("Farm Petals", "quest_petals", false),
			UI.Switch(
				"Farm Near Blooms",
				"quest_near_blooms",
				false,
				{ Indent = true, ShowIf = { Id = "quest_petals" } }
			),

			UI.Switch("Do Duped Tokens", "quest_duped_tokens", false),
			UI.Switch("Do Wind Shrine", "quest_windshrine", false),
			UI.Switch("Do Memory Match", "quest_memory_match", false),
			UI.Switch("Share Jelly Beans", "quest_share_beans", false),
			UI.Switch("Craft Items", "quest_craft", false),
			UI.Switch("Use Items", "quest_items", false),
			UI.Switch("Use Toys", "quest_toys", false),
			UI.Switch("Use Tools", "quest_tools", false),

			UI.Switch("Plant Planters", "quest_planters", false),
			UI.Dropdown("Allowed Planters", "quest_allowed_planters", QuestPlanters, nil, {
				ShowIf = { Id = "quest_planters" },
				Planter = true,
				Multiple = true,
				Width = 250,
			}),
			UI.Switch("Don't Harvest Smoking", "quest_planters_ignore_smoking", false, {
				ShowIf = { Id = "quest_planters" },
			}),

			UI.Switch("Prioritise Bears", "quest_bear_priority", false),
			UI.Dropdown("Bears To Prioritise", "quest_bear_priority_list", QuestNpcs.Names, nil, { Multiple = true }),
		}, { Right = true, Enabled_D = true }),

		UI.Folder("Main Quest Toggles", {
			UI.Switch("Auto Gummy Bear", "quest_gummybear", false),
			UI.Switch("Auto Robo Bear", "quest_robobear", false),
			UI.Switch("Auto Stick Bug", "quest_stickbug", false),
			UI.Switch("Auto Sun Bear", "quest_sunbear", false),
			UI.Switch("Auto Black Bear", "quest_blackbear", false),
			UI.Switch("Auto Mother Bear", "quest_motherbear", false),
			UI.Switch("Auto Panda Bear", "quest_pandabear", false),
			UI.Switch("Auto Science Bear", "quest_sciencebear", false),
			UI.Switch("Auto Dapper Bear", "quest_dapperbear", false),
			UI.Switch("Auto Onett", "quest_onett", false),
			UI.Switch("Auto Spirit Bear", "quest_spiritbear", false),
		}),

		UI.Folder("Repeatable Quest Toggles", {
			UI.Switch("Auto Black Bear", "quest_blackbear2", false),
			UI.Switch("Auto Brown Bear", "quest_brownbear", false),
			UI.Switch("Auto Bucko Bee", "quest_buckobee", false),
			UI.Switch("Auto Riley Bee", "quest_rileybee", false),
			UI.Switch("Auto Honey Bee", "quest_honeybee", false),
			UI.Switch("Auto Polar Bear", "quest_polarbear", false),
		}),

		UI.Folder("Sticker Quests", {
			UI.Switch("Collect Stickers For Quests", "quest_stickers", false, {
				Tooltip = "Walls, leaves and other places Atlas knows. Also does the Sticker-Seeker quest while that tool is equipped, turn it in at the Hive Hub",
			}),
			UI.Switch("Farm Fields For Bee Stickers", "quest_stickers_bees", false, {
				Tooltip = "Farms where your bees can find the sticker when nothing else is left to do. This can take very long",
			}),
			UI.Switch("Free Book Space For Quests", "quest_stickers_free", false, {
				Tooltip = "Discards one extra copy when a quest sticker is in the inbox and the book is full. Keeps at least one of each, and everything that is rare, limited, placed or needed by a quest",
			}),
			UI.Switch("Clear Other Wall Stickers", "quest_stickers_clear", false, {
				Tooltip = "Picks up and discards wall stickers that no quest needs so new ones can appear. Never discards stickers you already had",
			}),
			UI.Switch("Discard Rare Stickers", "quest_stickers_discard_rare", false, {
				Tooltip = "Rare wall stickers are kept while this is off",
			}),
		}, { Right = true }),

		UI.Folder("Feed Settings", {
			UI.Switch("Feed Bees", "quest_feed_bees", false),
			UI.Switch("Level Up Bees", "quest_level_bees", false),
			UI.Switch("Purchase Treats To Level Up", "quest_treats", false),
			UI.Switch("Use Royal Jelly", "quest_rj", false),

			UI.Dropdown("Allowed Bees To RJ", "quest_rj_bee_bl", {
				"BasicBee",
				"BomberBee",
				"BraveBee",
				"BumbleBee",
				"CoolBee",
				"HastyBee",
				"LookerBee",
				"RadBee",
				"RascalBee",
				"StubbornBee",
			}, nil, { Multiple = true, Blacklist = true }),
		}, { Right = true }),
	}),

	UI.NavBar("Beesmas Quests", {
		UI.Folder("Beesmas Quests", {
			UI.Switch("Do Beesmas Quests", "quest_xmas", false, {
				Tooltip = "Auto Complete Quests also needs to be enabled",
			}),
			UI.Switch("Prioritise Beesmas Quests", "quest_xmas_prio", false),
			UI.Dropdown("Auto Claim Beesmas Quests", "quest_xmas_claim", QuestNpcs.Names, nil, { Multiple = true }),
			UI.Button("Check Beesmas Quests", "quest_xmas_check"),
		}, { Enabled = true }),

		UI.Folder("Beesmas Tasks", {
			UI.Switch("Give Presents", "quest_presents", false, {
				Tooltip = "Uses the presents you have to get ornaments from the bears",
			}),
			UI.Switch("Defeat Snowbear", "quest_snowbear", false),
			UI.Switch("Do Robo Bear Challenge Tasks", "quest_rbc", false, {
				Tooltip = "Picks what quests need during RBC. Auto RBC also needs to be enabled",
			}),
			UI.Label("The other tasks use the settings in Quests > Quest Settings"),
		}, { Right = true, Enabled_D = true }),

		UI.Folder("Beesmas Bears", xmas_toggles, { Enabled_D = true }),
	}),
})
