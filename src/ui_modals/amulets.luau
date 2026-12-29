const Types = require("@s/types")
const Config = require("@s/core/config")
const Groups = require("@s/utils/constants/amulets")

const CreateModal = require("@s/library/elements/modal")
const CreateSlider = require("@s/library/elements/slider")
const CreateSwitch = require("@s/library/elements/switch")
const CreateLabel = require("@s/library/elements/label")

local modal_instance: Frame?

const function add_slider(box: Instance, title: string, id: string, max: number)
	const saved = Config.Values[id]
	CreateSlider(box, title, id, 1, max, if type(saved) == "number" then saved else 1, function(key, value, silent)
		Config.Set(key, value, silent)
	end)
end

return function(library: Types.UI, prefix: string)
	if modal_instance then
		modal_instance:Destroy()
		modal_instance = nil
		return
	end

	for _, group in Groups do
		if group.Prefix ~= prefix then
			continue
		end

		const modal = CreateModal(library.Screen, library.Main, group.Title)
		modal_instance = modal.Instance

		const box = modal.Box
		box.TextBox:Destroy()
		CreateLabel(box, "A new amulet is taken when its wanted stats are better.")
		CreateLabel(box, "Every stat counts when none is selected.")

		if group.Tiers then
			add_slider(box, "Min Tier (1 Bronze, 5 Supreme)", prefix .. "_min_tier", 5)
		end
		add_slider(box, "Min Wanted Stats", prefix .. "_min_stats", 4)

		const id = prefix .. "_stats"
		for _, stat in group.Stats do
			const saved = Config.Values[id]
			const enabled = type(saved) == "table" and saved[stat] == true

			CreateSwitch(box, stat, `{id}_{stat}`, enabled, function(_id, value)
				const config = Config.Values[id]
				const updated: { [string]: boolean? } = if type(config) == "table" then table.clone(config) else {}
				updated[stat] = if value then true else nil
				Config.Set(id, updated)
			end)
		end

		modal.Instance.Destroying:Once(function()
			modal_instance = nil
		end)
		return
	end
end
