const Types = require("@s/types")
const Sprouts = require("@s/listeners/state").Items.Sprout

const State = require("@s/state")
const Context = State.Context
const StateConfig = require("@s/core/config").State

const Remotes = require("@s/remotes")
const WindShrine = require("@s/features/wind_shrine")
const StickerStack = require("@s/features/sticker_stack")
const DapperShop = require("@s/features/dapper_shop")
const Condenser = require("@s/features/condenser")
const Movement = require("@s/movement")
const Reach = require("@s/features/reach")
const NightPlatforms = require("@s/movement/pathfinding/paths/night")
const Boosts = require("@s/features/boosts")
const Field = require("@s/movement/field")
const Farm = require("@s/tasks").Farm
const RBCHold = require("@s/features/rbc_hold")

const Services = require("@s/services")
const Player = Services.LocalPlayer
const Lighting = Services.Lighting
const Heartbeat = Services.RunService.Heartbeat
const WaitWhile = Services.WaitWhile

export type Toy = {
	Instance: Instance,
	Position: Vector3,
}

const toy_cooldowns: { [string]: number } = {}
const toy_playtime_cooldowns: { [string]: number } = {}

const bee_reqs: { [string]: number? } = {
	Samovar = 10,
	["Snow Machine"] = 10,
	["Treat Dispenser"] = 10,
	["Dapper Shop"] = 10,
	["Memory Match"] = 10,

	["Sprout Summoner"] = 15,
	["Mythic Meteor Shower"] = 15,
	["Mega Memory Match"] = 15,
	["Beesmas Feast"] = 15,
	["Strawberry Dispenser"] = 15,
	["Honeyday Candles"] = 15,
	["Sticker Stack"] = 15,

	["Glue Dispenser"] = 20,
	["Free Ant Pass Dispenser"] = 20,

	["Sticker Printer"] = 25,
	["Onett's Lid Art"] = 30,
	["Night Memory Match"] = 30,
	["Free Robo Pass Dispenser"] = 30,

	["Extreme Memory Match"] = 35,
	["Coconut Dispenser"] = 35,
	["Nectar Condenser"] = 35,
}

--- These have their own cooldown and don't use the button
const special_toys: { [string]: { GetCooldown: (Types.ClientStatCache) -> number, Run: () -> boolean }? } = {
	["Wind Shrine"] = { GetCooldown = WindShrine.GetCooldown, Run = WindShrine.Donate },
	["Sticker Stack"] = { GetCooldown = StickerStack.GetCooldown, Run = StickerStack.Activate },
	["Dapper Shop"] = { GetCooldown = DapperShop.GetCooldown, Run = DapperShop.Buy },
	["Nectar Condenser"] = { GetCooldown = Condenser.GetCooldown, Run = Condenser.Condense },
}

const toy_loot: { [string]: boolean? } = {
	["Honey Wreath"] = true,
	["Beesmas Feast"] = true,
	["Honeyday Candles"] = true,
	Samovar = true,
	Stockings = true,
	["Onett's Lid Art"] = true,
}

const gates: { [string]: string? } = {
	["Strawberry Dispenser"] = "Red HQ",
	["Honeyday Candles"] = "Red HQ",
	["Blueberry Dispenser"] = "Blue HQ",
	--needs a hat and boots
	["Dapper Shop"] = "Dapper Shop",
}

--- These change all the time, they don't lock the toy
const temporary_reqs: { [string]: boolean? } = {
	["Have Items"] = true,
	["Have Pollen"] = true,
	["During Robo Bear Challenge Round"] = true,
}

--- If the account has done everything that is needed to use it, like a quest or having enough bees
const function IsUnlocked(name: string, data: Types.ClientStatCache): boolean
	const toy = workspace.Toys:FindFirstChild(name)
	const bee_req = bee_reqs[name]
	const gate_name = gates[name]
	if not toy or bee_req and State.Bees < bee_req or gate_name and not Remotes.IsGateOpen(gate_name, data) then
		return false
	end

	const module = toy:FindFirstChild("Requirements")
	if not module or not module:IsA("ModuleScript") then
		return true
	end

	const reqs: { Types.StatReq } = {}
	for _, req in (require :: any)(module) do
		if not temporary_reqs[req.Type] then
			table.insert(reqs, req)
		end
	end
	return Remotes.StatTools.CheckReqs(data, reqs)
end

const function checks(name: string, data: Types.ClientStatCache): boolean
	const bee_req = bee_reqs[name]
	if bee_req and State.Bees < bee_req or RBCHold.HoldToy(name) then
		return false
	elseif name == "Coconut Dispenser" and Remotes.IsMobReady("CoconutCrab") then
		return false
	elseif
		name == "Night Memory Match"
		and (Lighting.ClockTime < 19 and Lighting.ClockTime > 5 or State.Humanoid.WalkSpeed > 50 or not NightPlatforms.IsOpen())
	then
		return false
	elseif
		(name == "Mythic Meteor Shower" or name == "Free Royal Jelly Dispenser" or name == "Gummy Beacon")
		and not StateConfig.cannon
	then
		return false
	end

	const gate_name = gates[name]
	if gate_name and not Remotes.IsGateOpen(gate_name, data) then
		return false
	end

	return true
end

const function get_printer_egg(data: Types.ClientStatCache): string?
	for egg in StateConfig.printer_eggs do
		const key = egg:gsub(" Egg", ""):gsub(" ", "")
		const amount = data.Eggs[key] or 0

		if amount > 0 then
			return egg
		end
	end
	return nil
end

const function GetCooldown(name: string, toy: Instance, data: Types.ClientStatCache): number
	if not checks(name, data) or name == "Glue Dispenser" and (data.Eggs.Gumdrops or 0) <= 0 then
		return 30
	end

	const special = special_toys[name]
	if special then
		return special.GetCooldown(data)
	elseif not IsUnlocked(name, data) then
		return 30
	end

	const now = workspace:GetServerTimeNow()
	if name == "Sticker Printer" then
		const last = data.SystemTimes.StickerPrinter
		if last and now - last < 3600 then
			return 3600 - (now - last)
		end

		if not get_printer_egg(data) then
			return 30
		end
	else
		local cooldown = toy_cooldowns[name]
		local playtime_cooldown = if not cooldown then toy_playtime_cooldowns[name] else nil

		if not cooldown and not playtime_cooldown then
			const cooldown2 = toy:FindFirstChild("Cooldown")
			const playtime_cooldown2 = if not cooldown then toy:FindFirstChild("PlaytimeCooldown") else nil

			if cooldown2 and cooldown2:IsA("NumberValue") then
				const val = cooldown2.Value
				cooldown = val
				toy_cooldowns[name] = val
			elseif playtime_cooldown2 and playtime_cooldown2:IsA("NumberValue") then
				const val = playtime_cooldown2.Value
				playtime_cooldown = val
				toy_playtime_cooldowns[name] = val
			else
				return 300
			end
		end

		if not cooldown and not playtime_cooldown then
			return 300
		end

		const last = data.ToyTimes[name]
		if cooldown and last and math.floor(now) - last < cooldown then
			return cooldown - (math.floor(now) - last)
		end

		if playtime_cooldown then
			const playtime = Remotes.StatTools.GetTotalPlaytime(data, true)
			if not playtime then
				return 30
			end

			const playtimes = data.ToyPlaytimes
			const elapsed = playtime - (playtimes and playtimes[name] or 0)

			if elapsed < playtime_cooldown then
				return playtime_cooldown - elapsed
			end
		end
	end

	const text, color = Remotes.Button("Toys", true, Player, toy)
	return if text and color ~= "Red" then 0 else 30
end

const function collect_loot(name: string): boolean
	-- stylua: ignore
	const field = if name == "Snow Machine" then "Blue Flower Field"
		elseif name == "Honeystorm" then "Clover Field"
		else nil

	if field then
		Field.Set(field)
	end

	const options: Types.Context = {
		Loot = true,
		Loot2 = name ~= "Snow Machine",
		IgnoreMask = true,
		IgnoreMats = true,
		IgnoreConvert = true,
		IgnoreSprinklers = true,
		IgnoreStatus = true,
	}

	if not field then
		options.Origin = State.Root.Position
		options.Range = 25

		options.IgnoreField = true
		options.IgnoreFlower = true
		options.IgnorePrio = true
		options.IgnoreHeight = name ~= "Onett's Lid Art"
	end

	--todo snowflake priority.sprout["6087969886"] = true

	const old = table.clone(Context)
	const end_time = os.clock() + (if field then 35 else 5)

	while not Context.Cancelled and State.Active and StateConfig.autofarm and os.clock() < end_time do
		Farm(options)
		Heartbeat:Wait()
	end

	if Context.Cancelled then
		return false
	end

	table.clear(Context)

	for key, value in old do
		Context[key] = value
	end

	return true
end

const function wait_for_loot(name: string)
	if name == "Stockings" then
		return
	end

	const started = tick()
	local scene

	WaitWhile(function()
		const scenes = debug.getupvalue(Remotes.CameraCutScenes, 3)
		const active = if type(scenes) == "table" then scenes[1] else nil

		if active and not active.Completed and active.StartTick >= started - 1 then
			if name ~= "Beesmas Feast" or active.ShowDur == 0.41 then
				scene = active
				return false
			end
		end

		return not Context.Cancelled
	end, if name == "Beesmas Feast" then 10 else 5)

	if scene then
		WaitWhile(function()
			return not Context.Cancelled and not scene.Completed
		end, 5)
	end
end

const function DoToy(name: string, toy: Toy, waypoints: Types.Path?): boolean
	const console = assert(State.Console)
	console.Status(true, "Doing", name)

	if not Movement.Move(toy.Position, name, waypoints, true) then
		--a short cannon flight or a bump ends the walk, so find a new way from here
		if Context.Cancelled or not Reach(toy.Position, name) then
			return false
		end
	end

	const data = Remotes.Cache()
	const instance = toy.Instance

	if GetCooldown(name, instance, data) > 0 then
		return true
	end

	const special = special_toys[name]
	if special then
		return special.Run()
	elseif name == "Sticker Printer" then
		const egg = get_printer_egg(data)
		const animator = Remotes.StickerPrinterAnimator

		if egg and not animator.IsAnimating then
			console.Status(nil, "Doing", name, `({egg})`)
			Remotes.Event.StickerPrinterActivate(egg)

			WaitWhile(function()
				return not Context.Cancelled and not animator.IsAnimating
			end, 5)
		end

		return not Context.Cancelled
	end

	const sprouts = name == "Sprout Summoner" and StateConfig.sprouts_enabled
	const sprouts_before: { [Instance]: boolean } = {}

	if sprouts then
		for sprout in Sprouts do
			sprouts_before[sprout] = true
		end
	end

	const booster = name:find("Field Booster", 1, true) ~= nil
	const boosts_before = if booster then Boosts.Signature() else ""

	console.Status(nil, "Doing", name)
	Remotes.Button("Toys", false, Player, instance)

	const activated = WaitWhile(function()
		if Context.Cancelled then
			return false
		end

		const _, color = Remotes.Button("Toys", true, Player, instance)
		return color ~= "Red"
	end, 5)

	if Context.Cancelled then
		return false
	end

	if not activated then
		--todo add a cooldown for individual toys
		return true
	end

	if booster then
		--the boost shows up a moment later; leaving before that means walking to the wrong field
		WaitWhile(function()
			return not Context.Cancelled and Boosts.Signature() == boosts_before
		end, 4)
	elseif toy_loot[name] then
		wait_for_loot(name)
		return not Context.Cancelled and collect_loot(name)
	elseif name == "Snow Machine" or name == "Honeystorm" then
		return collect_loot(name)
	elseif name:find("Memory Match", 1, true) then
		WaitWhile(function()
			return not Context.Cancelled
		end, 2)

		-- menus task will handle it
		return false
	elseif sprouts then
		const activated2 = WaitWhile(function()
			if Context.Cancelled then
				return false
			end

			for sprout in Sprouts do
				if not sprouts_before[sprout] then
					return false
				end
			end

			return true
		end, 2)

		return activated2 and not Context.Cancelled
	end
	--[[ if name == "Free Robo Pass Dispenser" then
		configs.rbcstart()
	elseif name == "Free Ant Pass Dispenser" then
		configs.antchallenge()
	end ]]

	return true
end

return {
	IsUnlocked = IsUnlocked,
	DoToy = DoToy,
	GetCooldown = GetCooldown,
}
