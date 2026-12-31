const State = require("@s/state")
const Config = require("@s/core/config")
const StateConfig = Config.State
const Values = Config.Values

const Services = require("@s/services")
const HttpService = Services.HttpService
const Player = Services.LocalPlayer
const ReplicatedStorage = Services.ReplicatedStorage
const Amulets = require(ReplicatedStorage.Amulets) :: any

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
	--- Of the list, nil is the first one
	Version: number?,
	--- Everything that was unlocked before, it's only turned on once so it can be turned off again
	Known: { [string]: boolean? },
	Planters: { [string]: boolean? },
}

type Account = {
	Owned: { [string]: boolean? },
	--- Bees of each type
	Hive: { [string]: number },
	--- What the amulets say that they do
	Amulets: string,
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

const function count_types(data: any): { [string]: number }
	const hive: { [string]: number } = {}
	for _, column in data.Honeycomb or {} do
		for _, bee in column do
			if type(bee) == "table" and type(bee.Type) == "string" then
				hive[bee.Type] = (hive[bee.Type] or 0) + 1
			end
		end
	end
	return hive
end

const function get_amulets_text(data: any): string
	const texts = {}
	for _, amulet in data.Amulets or {} do
		if type(amulet) == "table" then
			const ok, text = pcall(Remotes.SecureCall, Amulets.ModsDescription, ReplicatedStorage.Amulets, amulet)
			if ok and type(text) == "string" then
				table.insert(texts, text)
			end
		end
	end
	return table.concat(texts, "\n")
end

const function get_account(data: Types.ClientStatCache, owned: { [string]: boolean? }): Account
	return { Owned = owned, Hive = count_types(data), Amulets = get_amulets_text(data) }
end

const function planter_color(): string
	const route = StateConfig.prog_route
	return if route == "Red" or route == "White" then route else "Blue"
end

const function is_unlocked(
	unlock: Data.Unlock,
	data: Types.ClientStatCache,
	account: Account
): boolean
	if unlock.Color and unlock.Color ~= planter_color() then
		return false
	end
	if unlock.Types then
		local count = 0
		for _, name in unlock.Types do
			count += account.Hive[name] or 0
		end
		if count < (unlock.Count or 1) then
			return false
		end
	end
	if unlock.Passive and not string.find(account.Amulets, unlock.Passive, 1, true) then
		return false
	end
	if unlock.Jump and State.Humanoid.JumpPower < unlock.Jump then
		return false
	end
	if unlock.Bees and State.Bees < unlock.Bees or unlock.Item and not account.Owned[unlock.Item] then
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
	for id, value in unlock.Set or {} do
		changed = Config.Set(id, value) or changed
	end
	for _, id in unlock.On or {} do
		changed = Config.Set(id, true) or changed
	end
	return changed
end

--- The honey mask would stay on if the mask after it isn't owned
const function use_owned_mask(owned: { [string]: boolean? })
	if
		not (StateConfig.convert_honey_mask or StateConfig.convert_honey_mask_wreath)
		or owned[StateConfig.convert_default_mask]
	then
		return
	end
	const mask = Core.BestMask(owned, planter_color())
	if mask then
		Config.Set("convert_default_mask", mask)
	end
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
	const version = if current then current.Version or 1 else Data.Version
	local changed = current == nil or version ~= Data.Version
	state.Version = Data.Version
	const account = get_account(data, owned)

	for _, unlock in Data.List do
		if unlock.Always and version < 2 then
			state.Known[unlock.Name] = nil
		elseif state.Known[unlock.Name] then
			continue
		end

		const ok, unlocked = pcall(is_unlocked, unlock, data, account)
		if not ok or not unlocked then
			continue
		elseif not first and unlock.Requires and not Values[unlock.Requires] then
			continue
		end

		state.Known[unlock.Name] = true
		changed = true
		const is_new = not first and (unlock.Since or 1) <= version
		if (is_new or unlock.Always) and is_allowed(unlock.Group) and turn_on(unlock) then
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
	if not first and is_allowed("Gear") then
		use_owned_mask(owned)
	end
end

--- Turns on everything the account has unlocked, for the button
const function TurnOnAll(): { string }
	const data = Remotes.Cache()
	const owned = Progression.GetOwned()
	const account = get_account(data, owned)
	const names = {}

	for _, unlock in Data.List do
		if not is_allowed(unlock.Group) or unlock.Requires and not Values[unlock.Requires] then
			continue
		end

		const ok, unlocked = pcall(is_unlocked, unlock, data, account)
		if ok and unlocked and turn_on(unlock) then
			table.insert(names, unlock.Name)
		end
	end

	const planters = owned_planters(owned)
	if next(planters) and is_allowed("Planters") then
		use_best_planters(planters, {})
		table.insert(names, "Planters")
	end
	if is_allowed("Gear") then
		use_owned_mask(owned)
	end
	return names
end

return {
	Check = Check,
	TurnOnAll = TurnOnAll,
}
