const Types = require("@s/types")
const State = require("@s/state")
const StateConfig = require("@s/core/config").State
const Remotes = require("@s/remotes")
const Movement = require("@s/movement")
const Shops = require("@s/movement/shops")
const ReplicatedStorage = game:GetService("ReplicatedStorage")

const Core = require("@s/features/quest_actions/core")
const Game = require("@s/features/quest_actions/game")

--other treats are ingredients
const ITEM = "Treat"
const MAX_FEEDS = 10
--limits for buying
const MAX_HONEY_SHARE = 0.1
const BUY_SECONDS = 1800
local next_buy = 0

const ItemPackages = require(ReplicatedStorage.ItemPackages) :: any
const ShopMask = ReplicatedStorage.ItemPackages

const function find_cell(quest: Types.ActionQuest): Types.HiveCell?
	const level = quest.Level
	return if level then Core.LevelTarget(Core.Cells(Game.Stats().Honeycomb), level, quest.BeeType) else nil
end

const function Wait(quest: Types.ActionQuest): number
	if Core.Remaining(quest) < 1 or not find_cell(quest) then
		return 60
	end
	return if Game.Owned(ITEM) >= 1 or (StateConfig.quest_treats or quest.Force) and os.clock() >= next_buy then 0 else 60
end

--- Buys treats with honey, does nothing if they cost too much
const function buy(quest: Types.ActionQuest, amount: number)
	if not StateConfig.quest_treats and not quest.Force or amount < 1 or os.clock() < next_buy then
		return
	end

	const pack = { Category = "Eggs", Type = ITEM, Amount = amount }
	const function affordable(): boolean
		const cost = Remotes.SecureCall(ItemPackages.GetCost, ShopMask, table.clone(pack), Remotes.Cache())
		return type(cost) == "table"
			and cost.Category == "Honey"
			and type(cost.Amount) == "number"
			and cost.Amount <= (Game.Stats().Honey - (quest.Keep or 0)) * MAX_HONEY_SHARE
	end

	if not affordable() or not Movement.Move(Shops.TreatShop, "Treat Shop") or not affordable() then
		return
	end

	const console = assert(State.Console)
	console.Log(`{quest.Label or "Auto Quest"}: Buying {amount} treats`, State.QuestNote or "")

	--set before the call, so an answer that never comes can't lead to buying again right away
	next_buy = os.clock() + BUY_SECONDS
	if not Game.Event.ItemPackageEvent("Purchase", pack) then
		return
	end

	Game.UpdateStats()
end

const function Run(quest: Types.ActionQuest): Types.QuestActionResult
	const console = assert(State.Console)
	console.Status(true, `{quest.Label or "Auto Quest"}: Leveling up bees`)

	if not Game.GoToHive() then
		return if Game.Stopped() then "cancelled" else "failed"
	end

	local fed = false
	for _ = 1, MAX_FEEDS do
		if Game.Stopped() then
			return "cancelled"
		end

		const cell = find_cell(quest)
		if not cell then
			return "ok"
		end

		const bond, multiplier = Game.BondToLevel(cell, ITEM)
		if not bond or not multiplier or bond <= 0 then
			break
		end

		const value = assert(assert(Game.EggTypes[ITEM]).TreatValue)
		const needed = Core.TreatsNeeded(bond, value, multiplier, Game.Likes(cell.Bee.Type, ITEM))
		if needed < 1 then
			break
		end

		if Game.Owned(ITEM) < needed then
			buy(quest, needed - Game.Owned(ITEM))
			if Game.Stopped() then
				return "cancelled"
			elseif not Game.GoToHive() then
				return "failed"
			end
		end

		--without enough treats the bond still counts for later
		const amount = math.min(needed, Game.Owned(ITEM))
		if amount < 1 then
			break
		end

		console.Log(`{quest.Label or "Auto Quest"}: Feeding {amount} treats to {cell.Bee.Type} Bee (Lvl {cell.Bee.Lvl})`, State.QuestNote or "")
		if not Game.UseOnCell(cell, ITEM, amount) then
			return "failed"
		end

		fed = true
		if amount < needed then
			break
		end
		task.wait(0.5)
	end
	return if fed then "ok" else "failed"
end

return {
	Moves = true,
	Wait = Wait,
	Run = Run,
}
