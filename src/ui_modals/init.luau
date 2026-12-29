return {
	--no ui schema
	Changelogs = require("@s/ui_modals/changelogs"),

	Amulets = require("@s/ui_modals/amulets"),
	DupedTokens = require("@s/ui_modals/duped_tokens"),
	MemoryMatch = require("@s/ui_modals/memory_match"),
	Materials = require("@s/ui_modals/materials"),
	Stickers = require("@s/ui_modals/stickers"),
	Beequips = require("@s/ui_modals/beequips"),
	Smiley = require("@s/ui_modals/smiley"),
	Blooms = require("@s/ui_modals/blooms"),
	Petals = require("@s/ui_modals/petals"),
	Lobs = require("@s/ui_modals/lobs"),
	RBC = require("@s/ui_modals/rbc"),

	Schemas = {
		require("@s/ui_modals/schema/amulets"),
		require("@s/ui_modals/schema/duped_tokens"),
		require("@s/ui_modals/schema/memory_match"),
		require("@s/ui_modals/schema/materials"),
		require("@s/ui_modals/schema/stickers"),
		require("@s/ui_modals/schema/beequips"),
		require("@s/ui_modals/schema/smiley"),
		require("@s/ui_modals/schema/blooms"),
		require("@s/ui_modals/schema/petals"),
		require("@s/ui_modals/schema/lobs"),
		require("@s/ui_modals/schema/rbc_materials"),
		require("@s/ui_modals/schema/rbc_bees"),
		require("@s/ui_modals/schema/rbc_upgrades"),
		require("@s/ui_modals/schema/cog_amulet"),
	},
}
