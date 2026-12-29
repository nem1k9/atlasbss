const Types = require("@s/types")
const Config = require("@s/core/config")
const EggTypes = require("@s/services").ReplicatedStorage.EggTypes

const CreateModal = require("@s/library/elements/modal")
const CreateSlider = require("@s/library/elements/slider")
const CreateSwitch = require("@s/library/elements/switch")
const CreateLabel = require("@s/library/elements/label")

const ShowIf = require("@s/library/show_if")
const Utils = require("@s/library/utils")
const AddListLayout = Utils.AddListLayout

const GAP = 4

const modals: { [string]: { Schema: Types.SchemaTab, Text: { string } } } = {
	materials = {
		Schema = require("@s/ui_modals/schema/rbc_materials"),
		Text = { "Used from the chosen round on.", "Drives are used once per round." },
	},
	bees = {
		Schema = require("@s/ui_modals/schema/rbc_bees"),
		Text = { "Higher priority is chosen first.", "0 = decided by color and level." },
	},
	upgrades = {
		Schema = require("@s/ui_modals/schema/rbc_upgrades"),
		Text = { "0 = never, 1 = if it helps the preset,", "2 - 10 = always, highest first." },
	},
	cog_amulet = {
		Schema = require("@s/ui_modals/schema/cog_amulet"),
		Text = { "How important a stat is, 0 = ignored.", "All 0 = only take higher ranks." },
	},
}

const instances: { [string]: Frame? } = {}

const function set_value(id: string, value: Types.ConfigValue, silent: boolean?)
	Config.Set(id, value, silent)
end

--- The drives and materials have an icon in the game
const function add_icon(switch: any, name: string)
	const decal = EggTypes:FindFirstChild((string.gsub(name, " ", "")) .. "Icon")
	if decal and decal:IsA("Decal") then
		const icon = Instance.new("ImageLabel")
		icon.BackgroundTransparency = 1
		icon.Image = decal.Texture
		icon.Position = UDim2.fromOffset(25, 0)
		icon.Size = UDim2.fromOffset(20, 20)
		icon.Parent = switch
		switch.TextButton.TextLabel.Position = UDim2.fromOffset(50, 0)
	end
end

return function(library: Types.UI, name: "materials" | "bees" | "upgrades" | "cog_amulet")
	const open = instances[name]
	if open then
		open:Destroy()
		instances[name] = nil
		return
	end

	const data = modals[name]
	const modal = CreateModal(library.Screen, library.Main, data.Schema.Title)
	instances[name] = modal.Instance

	const box = modal.Box
	const search = box.TextBox

	const info = Instance.new("Frame")
	info.BackgroundTransparency = 1
	info.Size = UDim2.new(1, -20, 0, #data.Text * (17 + GAP) - GAP)
	AddListLayout(info, GAP)
	info.Parent = box

	for _, text in data.Text do
		CreateLabel(info, text)
	end

	const groups: { { Name: string, Frame: Frame } } = {}

	for _, folder in data.Schema.Children do
		if not folder or folder.Kind ~= "folder" then
			continue
		end

		const group = Instance.new("Frame")
		group.AutomaticSize = Enum.AutomaticSize.Y
		group.BackgroundTransparency = 1
		group.Size = UDim2.new(1, -20, 0, 0)
		AddListLayout(group, GAP)
		group.Parent = box
		table.insert(groups, { Name = string.lower(folder.Title), Frame = group })

		for _, item in folder.Children or {} do
			local instance: GuiObject?

			if item.Kind == "switch" then
				const switch =
					CreateSwitch(group, item.Title, item.ID, Config.Values[item.ID] == true, set_value, item.Options)
				add_icon(switch, item.Title)
				instance = switch
			elseif item.Kind == "slider" then
				const saved = Config.Values[item.ID]
				const initial = if type(saved) == "number" then saved else item.Default or item.Min
				instance =
					CreateSlider(group, item.Title, item.ID, item.Min, item.Max, initial, set_value, item.Options)
			end

			if instance then
				instance.Size = UDim2.new(1, 0, 0, 20)
			end
		end

		local apply_pending: (boolean) -> ()
		local refresh_pending = false

		apply_pending = ShowIf.Track(group, function()
			if refresh_pending then
				return
			end

			refresh_pending = true
			task.defer(function()
				refresh_pending = false

				if group.Parent then
					apply_pending(true)
				end
			end)
		end).ApplyPending
	end

	search:GetPropertyChangedSignal("Text"):Connect(function()
		const text = string.lower(search.Text)
		for _, group in groups do
			group.Frame.Visible = string.find(group.Name, text, 1, true) ~= nil
		end
	end)

	modal.Instance.Destroying:Once(function()
		instances[name] = nil
	end)
end
