const Types = require("@s/types")
const Config = require("@s/core/config")
const BeequipTypes = require("@s/remotes").BeequipTypes

const ShowIf = require("@s/library/show_if")
const CreateModal = require("@s/library/elements/modal")
const CreateSwitch = require("@s/library/elements/switch")

const modal_instances: { [string]: Frame? } = {}

return function(library: Types.UI, mode: "buy" | "delete")
	const modal_instance = modal_instances[mode]
	if modal_instance then
		modal_instance:Destroy()
		modal_instances[mode] = nil
		return
	end

	const id = `{mode}_beequips`
	const title = if mode == "buy" then "Beequips To Buy" else "Beequips To Delete"
	const modal = CreateModal(library.Screen, library.Main, title)
	modal_instances[mode] = modal.Instance

	const box = modal.Box
	const search = box.TextBox

	const names: { string } = {}
	for name: string, def in BeequipTypes do
		--permanent ones can't be deleted
		if mode == "buy" or not (def.Permanent or def.Unique) then
			table.insert(names, name)
		end
	end
	table.sort(names)

	const switches: { [GuiObject]: string } = {}
	const updates: { [string]: ((Types.ConfigValue) -> ())? } = {}
	const saved = Config.Values[id]

	for i, name in names do
		const switch_id = `{id}_{name}`
		const enabled = type(saved) == "table" and saved[name] == true

		const switch = CreateSwitch(box, name, switch_id, enabled, function(_id, value)
			const config = Config.Values[id]
			assert(type(config) == "table")

			const updated = table.clone(config)
			updated[name] = if value then true else nil
			Config.Set(id, updated)
		end)
		switch.LayoutOrder = i + 1

		const icon = Instance.new("ImageLabel")
		icon.BackgroundTransparency = 1
		icon.Image = BeequipTypes[name].Icon or ""
		icon.Position = UDim2.fromOffset(25, 0)
		icon.Size = UDim2.fromOffset(20, 20)
		icon.Parent = switch
		switch.TextButton.TextLabel.Position = UDim2.fromOffset(50, 0)

		switches[switch] = string.lower(name)
		updates[name] = Config.GetUpdateEvent(switch_id)
	end

	const unsubscribe = Config.Subscribe(id, function(value)
		if type(value) == "table" then
			for name, update in updates do
				if update then
					update(value[name] == true)
				end
			end
		end
	end)

	search:GetPropertyChangedSignal("Text"):Connect(function()
		const text = string.lower(search.Text)
		for switch, name in switches do
			ShowIf.SetVisible(switch, string.find(name, text, 1, true) ~= nil, false)
		end
	end)

	modal.Instance.Destroying:Once(function()
		modal_instances[mode] = nil
		unsubscribe()
	end)
end
