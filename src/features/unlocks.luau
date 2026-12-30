const State = require("@s/state")
const Config = require("@s/core/config")
const StateConfig = Config.State
const Values = Config.Values

const Services = require("@s/services")
const HttpService = Services.HttpService
const Player = Services.LocalPlayer

const Types = require("@s/types")
const Remotes = require("@s/remotes")
const Toys = require("@s/features/toys")
const NpcUnlocked = require("@s/features/npc_unlocked")
const Progression = require("@s/features/progression")

const Data = require("@s/utils/constants/unlocks")
const Planters = require("@s/utils/constants/progression").Planters
const Core = require("@s/features/unlocks_core")

--the game doesn't allow more at the same time
const MAX_PLANTERS = 3
const CYCLES = 5
--some requirements like the group are only known a moment after joining
const LEARN_SECONDS = 60
const SAVE_PATH = `atlas/_unlocks_{Player.UserId}.json`

type Saved = {
	--- Everything that was unlocked before, it's only turned on once so it can be turned off again
	Known: { [string]: boolean? },
	Planters: { [string]: boolean? },
}

local saved: Saved?
local learn_until = 0

const function load(): Saved?
	const ok, content = pcall(function()
		return HttpService:JSONDecode(readfile(SAVE_PATH))
	end)
	if ok and type(content) == "table" and type(content.Known) == "table" and type(content.Planters) == "table" then
		return content
	end
	return nil
end

const function save()
	const ok, err = pcall(function()
		writefile(SAVE_PATH, HttpService:JSONEncode(saved))
	end)
	if not ok then
		assert(State.Console).Warn(`Failed to save what is unlocked: {err}`)
	end
end

const function is_unlocked(
	unlock: Data.Unlock,
	data: Types.ClientStatCache,
	owned: { [string]: boolean? }
): boolean
	if unlock.Bees and State.Bees < unlock.Bees or unlock.Item and not owned[unlock.Item] then
		return false
	elseif unlock.Npc and not NpcUnlocked(unlock.Npc, data) then
		return false
	end
	return not unlock.Toy or Toys.IsUnlocked(unlock.Toy, data)
end

const function is_allowed(group: string): boolean
	return not (StateConfig.unlocks_groups_bl :: { [string]: boolean? })[group]
end

--- Returns false if everything was on already
const function turn_on(unlock: Data.Unlock): boolean
	local changed = false
	--the lists first, some switches turn themselves off when nothing is selected
	for id, name in unlock.Select or {} do
		const selected = Values[id]
		const new = if type(selected) == "table" then table.clone(selected :: any) else {}
		if not new[name] then
			new[name] = true
			changed = Config.Set(id, new) or changed
		end
	end
	for _, id in unlock.On or {} do
		changed = Config.Set(id, true) or changed
	end
	return changed
end

const function planter_color(): string
	const route = StateConfig.prog_route
	return if route == "Red" or route == "White" then route else "Blue"
end

const function owned_planters(owned: { [string]: boolean? }): { [string]: boolean? }
	const list: { [string]: boolean? } = {}
	for name in Planters do
		list[name] = owned[name]
	end
	return list
end

--- Uses the best planters of the account in the current method, `new` are the ones it didn't have before
const function use_best_planters(owned: { [string]: boolean? }, new: { string })
	const color = planter_color()
	const best = Core.BestPlanters(owned, Planters :: any, color, MAX_PLANTERS)
	if not best[1] then
		return
	end

	--quests ask for certain planters, so more than 3 can be useful
	if StateConfig.quest_planters and new[1] then
		const allowed = table.clone(StateConfig.quest_allowed_planters)
		for _, name in new do
			allowed[name] = true
		end
		Config.Set("quest_allowed_planters", allowed)
	end

	const console = assert(State.Console)
	const text = table.concat(best, ", ")
	if not StateConfig.planters_enabled then
		--the only method that needs no fields
		Config.Set("planters_method", "Nectar")
	end

	const method = StateConfig.planters_method
	if method == "Nectar" then
		const allowed: { [string]: boolean? } = {}
		for _, name in best do
			allowed[name] = true
		end
		Config.Set("planters_nectar_allowed_planters", allowed)

		if not StateConfig.planters_enabled then
			Config.Set("planters_nectar_preset", color)
			if not StateConfig.planters_nectar_harvest_after_time then
				Config.Set("planters_nectar_harvest_at_percentage", true)
			end
		end
	elseif method == "Manual" then
		const slots = {}
		for i = 1, MAX_PLANTERS do
			slots[i] = tostring(Values[`planters_manual_planter{i}_planter`])
			if not Values[`planters_manual_planter{i}_plant`] then
				slots[i] = ""
			end
		end

		for i, name in Core.FillSlots(slots, best) do
			if name == slots[i] then
				continue
			end
			const prefix = `planters_manual_planter{i}_`
			Config.Set(prefix .. "planter", name)
			Config.Set(prefix .. "plant", true)
			Config.Set(prefix .. "harvest", true)
		end
	elseif method == "Cycles" then
		for cycle = 1, CYCLES do
			const ids, slots = {}, {}
			for i = 1, MAX_PLANTERS do
				const id = `planters_cycles_cycle{cycle}_planter{i}`
				if Values[id] ~= "None" then
					table.insert(ids, id)
					table.insert(slots, tostring(Values[id]))
				end
			end
			for i, name in Core.FillSlots(slots, best) do
				Config.Set(ids[i], name)
			end
		end
	end

	if not StateConfig.planters_enabled then
		Config.Set("planters_enabled", true)
	end
	console.Log(`Auto Turn On: Using {text}`)
end

const function announce(unlock: Data.Unlock)
	const notify = assert(State.Notify)
	assert(State.Console).Log(`Auto Turn On: {unlock.Name} is unlocked and turned on`)
	notify("Auto Turn On", `{unlock.Name} is unlocked and turned on`)
end

--- Turns on what was unlocked since the last check. The first minute of an account only remembers what it has
const function Check()
	const data = Remotes.Cache()
	--not loaded yet
	if State.Bees ~= Remotes.StatTools.CountBees() then
		return
	end

	const owned = Progression.GetOwned()
	const planters = owned_planters(owned)

	local current = saved or load()
	if not current then
		learn_until = os.clock() + LEARN_SECONDS
	end

	const first = os.clock() < learn_until
	const state: Saved = current or { Known = {}, Planters = {} }
	saved = state
	local changed = current == nil

	for _, unlock in Data.List do
		if state.Known[unlock.Name] then
			continue
		end

		const ok, unlocked = pcall(is_unlocked, unlock, data, owned)
		if not ok or not unlocked then
			continue
		elseif not first and unlock.Requires and not Values[unlock.Requires] then
			continue
		end

		state.Known[unlock.Name] = true
		changed = true
		if not first and is_allowed(unlock.Group) and turn_on(unlock) then
			announce(unlock)
		end
	end

	const new_planters: { string } = {}
	for name in planters do
		if not state.Planters[name] then
			state.Planters[name] = true
			table.insert(new_planters, name)
			changed = true
		end
	end

	if changed then
		save()
	end
	if new_planters[1] and not first and is_allowed("Planters") then
		use_best_planters(planters, new_planters)
	end
end

--- Turns on everything the account has unlocked, for the button
const function TurnOnAll(): { string }
	const data = Remotes.Cache()
	const owned = Progression.GetOwned()
	const names = {}

	for _, unlock in Data.List do
		if not is_allowed(unlock.Group) or unlock.Requires and not Values[unlock.Requires] then
			continue
		end

		const ok, unlocked = pcall(is_unlocked, unlock, data, owned)
		if ok and unlocked and turn_on(unlock) then
			table.insert(names, unlock.Name)
		end
	end

	const planters = owned_planters(owned)
	if next(planters) and is_allowed("Planters") then
		use_best_planters(planters, {})
		table.insert(names, "Planters")
	end
	return names
end

return {
	Check = Check,
	TurnOnAll = TurnOnAll,
}
