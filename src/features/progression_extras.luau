const Types = require("@s/types")
const State = require("@s/state")
const StateConfig = require("@s/core/config").State
const Remotes = require("@s/remotes")
const Movement = require("@s/movement")

const Progression = require("@s/features/progression")
const Core = require("@s/features/progression_core")
const Game = require("@s/features/quest_actions/game")
const Craft = require("@s/features/quest_actions/craft")
const Level = require("@s/features/quest_actions/level")
const RoyalJelly = require("@s/features/quest_actions/rj")

export type Extra = {
	Setting: string,
	--- Seconds until it can be done
	Wait: () -> number,
	--- False when it didn't work
	Run: () -> boolean,
}

const LABEL = "Auto Progression"
--a finished order has to be taken before anything else can be crafted, so quests don't wait too long
const MAX_CRAFT = 25
const MAX_EGGS = 5
const EGG_SHARE = 0.5
const JELLY_AMOUNT = 10
const IDLE_SECONDS = 30

const function plan_craft(): (string?, number)
	const target, waiting = Progression.Next()
	if not waiting then
		return nil, 0
	end

	const keep: { [string]: number? } = {}
	for _, other in { target or waiting, waiting } do
		for _, cost in other.Info.Costs do
			if cost.Type and cost.Category ~= "Honey" then
				keep[cost.Type] = math.max(keep[cost.Type] or 0, cost.Amount)
			end
		end
	end

	const data = Remotes.Cache()
	return Core.PlanCraft(waiting.Missing, Craft.Recipes :: any, Game.Owned, keep, function(recipe)
		return Remotes.StatTools.CheckReqs(data, recipe.Requirements :: any) == true
	end, MAX_CRAFT)
end

const craft: Extra = {
	Setting = "prog_craft",
	Wait = function()
		const left = Craft.OrderLeft()
		if left then
			return if left > 0 then left + 1 else 0
		end
		return if plan_craft() then 0 else IDLE_SECONDS
	end,

	Run = function()
		const _, platform = Game.GetToy("Blender")
		const console = assert(State.Console)
		console.Status(nil, `{LABEL}: Going to the Blender`)
		if not platform or not Movement.Move(platform.Position, "Blender") then
			return false
		end

		if Craft.OrderLeft() == 0 then
			--this is also how the menu takes the items of a finished order
			Game.Event.BlenderCommand("StopOrder")
			Game.Stats().BlenderState = nil
			task.wait(1)
			Game.UpdateStats()
		end
		if Craft.OrderLeft() then
			return true
		end

		const recipe, count = plan_craft()
		if not recipe then
			return true
		end

		console.Log(`{LABEL}: Crafting {count} {Progression.ItemName(recipe)}`)
		const order = Game.Event.BlenderCommand("PlaceOrder", { Recipe = recipe, Count = count })
		if type(order) ~= "table" then
			return false
		end
		Game.Stats().BlenderState = order
		return true
	end,
}

const function empty_cell(): (number?, number?)
	const stats = Game.Stats() :: any
	return Core.EmptyCell(stats.Honeycomb, stats.UnlockedCells or 0)
end

const function buy(pack: Progression.Pack, shop: string, share: number?): boolean
	if not Progression.CanSpend(pack, share) or not Progression.GoToShop(shop) then
		return false
	end

	--honey could have been used on the way
	if not Progression.CanSpend(pack, share) then
		return false
	end
	if not Game.Event.ItemPackageEvent("Purchase", table.clone(pack)) then
		return false
	end
	Game.UpdateStats()
	return true
end

const EGG: Progression.Pack = { Category = "Eggs", Type = "Basic", Amount = 1 }
const bees: Extra = {
	Setting = "prog_hive_fill",
	Wait = function()
		--hatching would end the challenge
		if not empty_cell() or Game.InChallenge() then
			return IDLE_SECONDS
		end
		return if Game.Owned("Basic") >= 1 or Progression.CanSpend(EGG, EGG_SHARE) then 0 else IDLE_SECONDS
	end,

	Run = function()
		const console = assert(State.Console)
		console.Status(nil, `{LABEL}: Filling empty hive slots`)

		if Game.Owned("Basic") < 1 then
			const stats = Game.Stats() :: any
			local empty = stats.UnlockedCells or 0
			for _, column in stats.Honeycomb do
				for _, bee in column do
					if type(bee) == "table" and bee.Type ~= "Empty" then
						empty -= 1
					end
				end
			end

			--the shop only sells one at a time
			for i = 1, math.min(empty, MAX_EGGS) do
				if Game.Stopped() or not buy(EGG, "BasicEggShop", EGG_SHARE) then
					break
				end
				console.Log(`{LABEL}: Bought a Basic Egg`)
				task.wait(0.5)
			end
		end

		if Game.Owned("Basic") < 1 or not Game.GoToHive() then
			return false
		end

		while Game.Owned("Basic") >= 1 and not Game.Stopped() and not Game.InChallenge() do
			const x, y = empty_cell()
			if not x or not y then
				break
			end
			if not Game.UseOnCell({ X = x, Y = y } :: any, "Basic", 1) then
				return false
			end
			console.Log(`{LABEL}: Hatched a bee in hive slot {(y - 1) * 5 + x}`)
			task.wait(1)
		end
		return true
	end,
}

const JELLY: Progression.Pack = { Category = "Eggs", Type = "RoyalJelly", Amount = JELLY_AMOUNT }
const JELLY_QUEST: Types.ActionQuest = { Type = "RJ", Amount = JELLY_AMOUNT, Force = true, Label = LABEL }
const jelly: Extra = {
	Setting = "prog_hive_rj",
	Wait = function()
		const wait = RoyalJelly.Wait(JELLY_QUEST)
		if wait > 0 and Game.Owned("RoyalJelly") < 1 and RoyalJelly.HasTarget() and Progression.CanSpend(JELLY) then
			return 0
		end
		return wait
	end,

	Run = function()
		if Game.Owned("RoyalJelly") < 1 then
			const console = assert(State.Console)
			console.Status(nil, `{LABEL}: Buying Royal Jelly`)
			if not buy(JELLY, "RoyalJellyShop") then
				return false
			end
			console.Log(`{LABEL}: Bought {JELLY_AMOUNT} Royal Jelly`)
		end
		return RoyalJelly.Run(JELLY_QUEST) == "ok"
	end,
}

const function level_quest(): Types.ActionQuest
	return {
		Type = "Level",
		Amount = 1,
		Level = StateConfig.prog_hive_target,
		Force = true,
		Label = LABEL,
		Keep = Progression.GetKeep(),
	}
end

const level: Extra = {
	Setting = "prog_hive_level",
	Wait = function()
		return Level.Wait(level_quest())
	end,
	Run = function()
		return Level.Run(level_quest()) == "ok"
	end,
}

--most important first
return { craft, bees, jelly, level }
