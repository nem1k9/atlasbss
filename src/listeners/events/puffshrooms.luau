const State = require("@s/state")
const Context = State.Context

const StateConfig = require("@s/core/config").State
const Listeners = require("@s/core/listeners")
const FindField = require("@s/movement/field").Find

const Manager = require("@s/core/manager")
const EnabledTasks = Manager.EnabledTasks

const Core = require("@s/features/puffshrooms_core")
const Puffs = require("@s/features/puffshrooms")

const Items = require("@s/listeners/state").Items
const Puffshrooms = Items.Puffshroom

const MODEL_PREFIX = "^PuffballMushroomModel(%a+)$"

const function get_gui(instance: Instance): Instance?
	const top = instance:FindFirstChild("Puffball Top")
	const attach = if top then top:FindFirstChild("Attachment") else nil
	return if attach then attach:FindFirstChild("Gui") else nil
end

const function find_gui_info(instance: Instance): (number, TextLabel?)
	const root = get_gui(instance) or instance

	local level = 1
	local time_label: TextLabel?

	for _, child in root:GetDescendants() do
		if not child:IsA("TextLabel") then
			continue
		end

		const text = child.Text

		--"Lvl" or "Level"
		const lvl = string.match(text, "L[ev]+l%.?%s*(%d+)")
		if lvl then
			level = tonumber(lvl) or level
		end

		const is_time = string.match(text, "^%d+:%d+$")
			or string.match(text, "^%d+s$")
			or string.find(child.Name, "Time", 1, true)

		if not time_label and is_time then
			time_label = child
		end
	end

	return level, time_label
end

const function should_interrupt(instance: Instance): boolean
	const t1 = State.Task1
	const data = Puffshrooms[instance]
	if not t1 or not data or not Puffs.IsAllowed(instance, data) then
		return false
	end

	const prio = Manager.Priorities.puffshrooms
	if t1.Name ~= "puffshrooms" then
		return prio ~= nil and prio < t1.Priority
	end

	const current_prio = Items.PuffshroomCurrentPrio
	const hunt_rarity = Core.RARITIES[StateConfig.puffs_hunt_rarity] or 3

	return current_prio ~= nil and data.Rarity >= hunt_rarity and Core.HUNT_PRIORITY + data.Rarity > current_prio
end

const function added(instance: Instance)
	const rarity_name = string.match(instance.Name, MODEL_PREFIX)
	const rarity = if rarity_name then Core.RARITIES[rarity_name] else nil
	if not rarity_name or not rarity then
		return
	end

	const stem = instance:WaitForChild("Puffball Stem", 2)
	if not stem or not stem:IsA("BasePart") then
		return
	end

	--the text can come after the model
	local level, time_label = find_gui_info(instance)
	for _ = 1, 10 do
		if time_label or not instance.Parent then
			break
		end

		task.wait(0.1)
		level, time_label = find_gui_info(instance)
	end

	const pos = stem.Position
	const field = FindField(pos)
	if not field or not instance.Parent or not State.Active or not Puffs.Enabled() then
		return
	end

	Puffshrooms[instance] = {
		Pos = pos,
		Field = field,

		Rarity = rarity,
		RarityName = rarity_name,
		Level = level,

		TimeLabel = time_label,
	}

	EnabledTasks.puffshrooms = true

	if should_interrupt(instance) then
		Items.PuffshroomCurrentPrio = nil
		Context.Cancelled = true
	end
end

const function removed(instance: Instance)
	Puffshrooms[instance] = nil
end

return function()
	const enabled = Puffs.Enabled()

	if enabled and not Listeners.Get("puffs1") then
		const happenings = workspace:FindFirstChild("Happenings")
		const puffs = if happenings then happenings:FindFirstChild("Puffshrooms") else nil

		if puffs then
			Listeners.Add("puffs1", puffs.ChildAdded:Connect(added))
			Listeners.Add("puffs2", puffs.ChildRemoved:Connect(removed))

			for _, instance in puffs:GetChildren() do
				task.spawn(added, instance)
			end
		end
	elseif not enabled then
		table.clear(Puffshrooms)
		EnabledTasks.puffshrooms = nil
		Items.PuffshroomCurrentPrio = nil

		Listeners.Disconnect("puffs1")
		Listeners.Disconnect("puffs2")
	end

	--picks again with the new settings
	const t1 = State.Task1
	if t1 and t1.Name == "puffshrooms" then
		Context.Cancelled = true
	end
end
