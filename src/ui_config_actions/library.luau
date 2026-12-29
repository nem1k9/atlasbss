const Types = require("@s/types")
const Modals = require("@s/ui_modals")

const Config = require("@s/core/config")
const StateConfig = Config.State
const OnChange = Config.OnChange

return function(library: Types.UI)
	const function update_title(value: Config.ConfigValue?)
		library.SetTitle(if type(value) == "string" then value else nil)
	end

	OnChange("window_title", update_title)
	update_title(StateConfig.window_title)

	const function update_scale(value: Config.ConfigValue?)
		if type(value) == "number" then
			library.SetScale(value)
		end
	end

	OnChange("window_scale", update_scale)
	if StateConfig.window_scale ~= 1 then
		update_scale(StateConfig.window_scale)
	end

	const function update_background(value: Config.ConfigValue?)
		library.SetBackground(if type(value) == "string" then value else "")
	end

	OnChange("window_background", update_background)
	update_background(StateConfig.window_background)

	const function update_mobile_toggle(value: Config.ConfigValue?)
		library.SetMobileToggle(value == true)
	end

	OnChange("mobile_toggle", update_mobile_toggle)
	update_mobile_toggle(StateConfig.mobile_toggle)

	if StateConfig.mobile_toggle and StateConfig.start_minimized then
		library.Main.Visible = false
	end

	for _, prefix in { "amulet_kb", "amulet_snail", "amulet_ant" } do
		OnChange(prefix .. "_open", function()
			Modals.Amulets(library, prefix)
		end)
	end

	OnChange("duped_tokens_open", function()
		Modals.DupedTokens(library)
	end)

	OnChange("smiley_open", function()
		Modals.Smiley(library)
	end)

	OnChange("blooms_open", function()
		Modals.Blooms(library)
	end)

	OnChange("petals_open", function()
		Modals.Petals(library)
	end)

	OnChange("lobs_open", function()
		Modals.Lobs(library)
	end)

	OnChange("planters_rewards_open", function()
		Modals.PlanterRewards(library)
	end)

	OnChange("memorymatch_bl_open", function()
		Modals.MemoryMatch(library)
	end)

	OnChange("materials_open", function()
		Modals.Materials(library)
	end)

	OnChange("sticker_stacker_open", function()
		Modals.Stickers(library, "stacker")
	end)

	OnChange("sticker_discard_open", function()
		Modals.Stickers(library, "discard")
	end)

	OnChange("bqs_buy_open", function()
		Modals.Beequips(library, "buy")
	end)

	OnChange("bqs_del_open", function()
		Modals.Beequips(library, "delete")
	end)

	OnChange("rbc_materials_open", function()
		Modals.RBC(library, "materials")
	end)

	OnChange("rbc_beepriority_open", function()
		Modals.RBC(library, "bees")
	end)

	OnChange("rbc_upgrades_open", function()
		Modals.RBC(library, "upgrades")
	end)

	OnChange("amulet_cog_open", function()
		Modals.RBC(library, "cog_amulet")
	end)

	OnChange("changelogs_open", function()
		Modals.Changelogs(library)
	end)
end
