const Types = require("@s/types")
const Config = require("@s/core/config")
const Schema = require("@s/ui_modals/schema/planter_rewards")

const PlanterRewards = require("@s/features/planters/rewards")
const Utils = require("@s/library/utils")
const CreateModal = require("@s/library/elements/modal")
const CreateFolder = require("@s/library/elements/folder")
const CreateLabel = require("@s/library/elements/label")
const CreateSwitch = require("@s/library/elements/switch")
const ShowIf = require("@s/library/show_if")

const OTHER_ID = "planters_rewards_other"
local modal_instance: Frame?

const function get_names(): { string }
	for _, folder in Schema.Children do
		for _, item in folder.Children or {} do
			if item.Kind == "dropdown" and item.ID == OTHER_ID then
				return item.Values :: { string }
			end
		end
	end
	return {}
end

return function(library: Types.UI)
	if modal_instance then
		modal_instance:Destroy()
		modal_instance = nil
		return
	end

	const modal = CreateModal(library.Screen, library.Main, "Monthly Planter Rewards", Vector2.new(440, 200))
	modal_instance = modal.Instance

	const box = modal.Box
	const switches: { [GuiObject]: string } = {}

	const function add_folder(title: string, order: number)
		const folder = CreateFolder(nil, title, box, nil, { Enabled = true })
		folder.Instance.BackgroundColor3 = Utils.ModalTabsBackColor
		folder.Instance.LayoutOrder = order
		return folder.Box
	end

	const other = add_folder("Other Rewards To Farm", 1)
	const updates: { [string]: (Types.ConfigValue) -> () } = {}
	const saved = Config.Values[OTHER_ID]

	for _, name in get_names() do
		const id = `{OTHER_ID}_{name}`
		const enabled = type(saved) == "table" and saved[name] == true

		const switch = CreateSwitch(other, name, id, enabled, function(_id, value)
			const config = Config.Values[OTHER_ID]
			assert(type(config) == "table")

			const updated = table.clone(config)
			updated[name] = if value then true else nil
			Config.Set(OTHER_ID, updated)
		end)

		switches[switch] = string.lower(name)
		updates[name] = Config.GetUpdateEvent(id)
	end

	const unsubscribe = Config.Subscribe(OTHER_ID, function(value)
		if type(value) == "table" then
			for name, update in updates do
				update(value[name] == true)
			end
		end
	end)

	const timers = add_folder("Collected Already", 2)
	CreateLabel(timers, "Fields and times are from the wiki, not from the game")

	for _, timer in PlanterRewards.GetTimers() do
		const reward = timer.Reward
		const title = `{reward.Name}: {reward.Planter} ({table.concat(reward.Fields, ", ")})`

		const switch = CreateSwitch(
			timers,
			title,
			`planters_rewards_timer_{reward.ID}`,
			timer.Left > 0,
			function(_id, value)
				PlanterRewards.SetCollected(reward.ID, value)
			end
		)
		switches[switch] = string.lower(title)
	end

	const search = box.TextBox
	search:GetPropertyChangedSignal("Text"):Connect(function()
		const text = string.lower(search.Text)
		for switch, name in switches do
			ShowIf.SetVisible(switch, string.find(name, text, 1, true) ~= nil, false)
		end
	end)

	modal.Instance.Destroying:Once(function()
		modal_instance = nil
		unsubscribe()
	end)
end
