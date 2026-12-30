const State = require("@s/state")
const Context = State.Context
const StateConfig = require("@s/core/config").State

const Remotes = require("@s/remotes")
const Move = require("@s/movement").Move
const GetPath = require("@s/movement/pathfinding").GetPath
const Shops = require("@s/movement/shops") :: { [string]: Vector3 }
const FormatNum = require("@s/utils/format").FormatNum

const Data = require("@s/utils/constants/progression")
const Core = require("@s/features/progression_core")
const CoreItems = Data.Items :: { [string]: any }
const UpdateStats = require("@s/features/quest_actions/game").UpdateStats

const Services = require("@s/services")
const ReplicatedStorage = Services.ReplicatedStorage
const Player = Services.LocalPlayer
const WaitWhile = Services.WaitWhile

const ItemPackages = require(ReplicatedStorage.ItemPackages) :: any
const EggTypes = require(ReplicatedStorage.EggTypes) :: any
const RETRY_SECONDS = 600
const GUMMY_SHOP = "GummyBearShop"
const SLOT_SHOP = "Mountaintop"

--- What can be spent on bees at once, so the next item isn't delayed too much
const HONEY_SHARE = 0.1

export type Pack = { Category: string, Type: string, Amount: number? }

const retry_at: { [string]: number? } = {}

const function call(name: string, pack: Pack): any
	const ok, result =
		pcall(Remotes.SecureCall, ItemPackages[name], ReplicatedStorage.ItemPackages, table.clone(pack), Remotes.Cache())
	return if ok then result else nil
end

const function get_pack(step: Core.Step): Pack
	if step.Slots then
		return { Category = "HiveSlot", Type = "Hive Slot", Amount = 1 }
	end
	const item = Data.Items[step.Name]
	return { Category = item.Category, Type = item.Type or step.Name, Amount = if item.Category == "Eggs" then 1 else nil }
end

const function get_slots(): number
	return (Remotes.Cache() :: any).UnlockedCells or 0
end

--- Every gear and planter of the account
const function GetOwned(): { [string]: boolean? }
	const cache = Remotes.Cache() :: any
	const owned: { [string]: boolean? } = {}
	for _, list in { cache.Accessories, cache.Collectors, cache.Sprinklers, cache.Parachutes } do
		for _, name in list do
			owned[name] = true
		end
	end

	--planters that are in a field aren't in the inventory
	const planted: { [string]: boolean? } = {}
	for _, planter in Remotes.GetPlanters() do
		planted[planter.Type] = true
	end
	for name, planter in Data.Planters do
		if planted[planter.Type] or (cache.Eggs[`{planter.Type}Planter`] or 0) > 0 then
			owned[name] = true
		end
	end
	return owned
end

const function get_info(step: Core.Step): Core.Info?
	const pack = get_pack(step)
	const cost = call("GetCost", pack)
	if type(cost) ~= "table" then
		return nil
	end
	return {
		Costs = if cost[1] then cost else { cost },
		Allowed = call("CanPurchase", pack) == true,
	}
end

--- The route text and if it's a custom one
const function GetRoute(): (string, boolean)
	const route = Data.Routes[StateConfig.prog_route]
	return route or tostring(StateConfig.prog_custom or ""), route == nil
end

--- Honey that has to stay, everything if the setting can't be read
const function GetKeep(): number
	return Core.ParseHoney(tostring(StateConfig.prog_keep or "")) or math.huge
end

--- The next target and the first one that waits for materials
const function Next(): (Core.Target?, Core.Target?)
	const text, custom = GetRoute()
	const steps = Core.ParseRoute(text, CoreItems)
	const owned = GetOwned()
	const slots = get_slots()
	const now = os.clock()

	const function is_done(step: Core.Step): boolean
		const retry = retry_at[step.Name]
		if retry and now < retry then
			return true
		elseif step.Slots then
			return StateConfig.prog_skip_slots or slots >= math.min(step.Slots, 50)
		end
		return owned[step.Name] == true or not custom and Core.Superseded(step.Name, owned, CoreItems)
	end

	const eggs = Remotes.Cache().Eggs
	return Core.Next(steps, is_done, get_info, function(name)
		return eggs[name] or 0
	end, Player.CoreStats.Honey.Value - GetKeep())
end

--- If this can be bought without touching the honey that stays
const function CanSpend(pack: Pack, share: number?): boolean
	const cost = call("GetCost", pack)
	return type(cost) == "table"
		and cost.Category == "Honey"
		and type(cost.Amount) == "number"
		and cost.Amount <= (Player.CoreStats.Honey.Value - GetKeep()) * (share or HONEY_SHARE)
		and call("CanPurchase", pack) == true
end

const function item_name(key: string): string
	const ok, data = pcall(EggTypes.Get, key)
	return if ok and type(data) == "table" and type(data.DisplayName) == "string" then data.DisplayName else key
end

const function requirement_text(step: Core.Step): string
	const list = call("PurchaseRequirements", get_pack(step))
	const parts = {}
	for _, req in if type(list) == "table" then list else {} do
		if req.Type == "Completed Quests" then
			table.insert(parts, `{req.Amount} quests from {req.VisiblePoolName or req.Pool or "?"}`)
		elseif req.Type == "Earn Badges" then
			table.insert(parts, `{req.Amount} badges of tier {req.Tier}`)
		else
			table.insert(parts, tostring(req.Type))
		end
	end
	return if parts[1] then table.concat(parts, ", ") else "not available yet"
end

--- What is next and what it still needs, for the menu
const function Describe(): (string, string)
	const target = Next()
	if not target then
		return "Next: nothing left in this route", "Needs: -"
	end

	const parts = {}
	if not target.Info.Allowed then
		table.insert(parts, requirement_text(target.Step))
	end
	for _, missing in target.Missing do
		const name = if missing.Name then item_name(missing.Name) else "Honey"
		table.insert(parts, `{name} {FormatNum(missing.Have)}/{FormatNum(missing.Need)}`)
	end

	const name = if target.Step.Slots then `Hive Slot {get_slots() + 1}` else target.Step.Name
	return `Next: {name}`,
		if target.Ready
			then "Needs: nothing, ready to buy"
			else `Needs: {if parts[1] then table.concat(parts, ", ") else "materials that are kept for an earlier item"}`
end

const function GoToShop(shop: string): boolean
	const pos = Shops[shop]
	--it can only be entered with gumdrops, Move does that for this name
	if shop == GUMMY_SHOP then
		return Move(pos, "Gummyballer")
	end

	--walking without a path would reset the character
	if
		(State.Root.Position - pos).Magnitude > 9
		and not GetPath(State.Root.Position, pos, StateConfig.cannon, StateConfig.jump_shortcuts)
	then
		return false
	end
	return Move(pos, shop)
end

const function is_bought(step: Core.Step, slots: number): boolean
	return if step.Slots then get_slots() > slots else GetOwned()[step.Name] == true
end

--- Goes to the shop and buys one thing. False when it was interrupted
const function Buy(step: Core.Step): boolean
	const console = assert(State.Console)
	const label = if step.Slots then "a Hive Slot" else step.Name
	const shop = if step.Slots then SLOT_SHOP else Data.Items[step.Name].Shop
	console.Status(nil, "Auto Progression: Buying", label)

	--set before everything else, so an answer that never comes can't lead to buying again right away
	retry_at[step.Name] = os.clock() + RETRY_SECONDS
	if not GoToShop(shop) then
		if Context.Cancelled then
			retry_at[step.Name] = nil
			return false
		end
		console.Warn(`Auto Progression: Could not reach the shop for {label}, trying again in 10 minutes`)
		return true
	end

	--honey or materials could have been used on the way
	retry_at[step.Name] = nil
	const target = Next()
	if not target or not target.Ready or target.Step.Name ~= step.Name then
		return false
	end
	retry_at[step.Name] = os.clock() + RETRY_SECONDS

	const slots = get_slots()
	--the same data the shop menu sends
	const success = (Remotes.Event :: any).ItemPackageEvent("Purchase", get_pack(step))
	if success then
		UpdateStats()
	end

	const bought = success
		and WaitWhile(function()
			return not is_bought(step, slots)
		end, 10)

	if not bought then
		console.Warn(`Auto Progression: Failed to buy {label}, trying again in 10 minutes`)
		return true
	end

	retry_at[step.Name] = nil
	console.Log(`Auto Progression: Bought {label}`)
	return true
end

return {
	GetOwned = GetOwned,
	GetKeep = GetKeep,
	CanSpend = CanSpend,
	GoToShop = GoToShop,
	ItemName = item_name,

	GetRoute = GetRoute,
	Next = Next,
	Describe = Describe,
	Buy = Buy,
}
