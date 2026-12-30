const Types = require("@s/types")
const State = require("@s/state")
const Remotes = require("@s/remotes")
const Movement = require("@s/movement")
const Quests = require("@s/features/quests")
const ReplicatedStorage = game:GetService("ReplicatedStorage")

const Core = require("@s/features/quest_actions/core")
const Game = require("@s/features/quest_actions/game")

const Recipes = debug.getupvalue(require(ReplicatedStorage.BlenderRecipes).Get, 1) :: {
	[string]: Types.BlenderRecipe?,
}

--- Seconds until the current order is finished, nil without an order. The blender runs on playtime
const function order_left(): number?
	const stats = Game.Stats()
	const order = stats.BlenderState
	if not order then
		return nil
	end

	const recipe = Recipes[order.Recipe]
	if not recipe or not stats.PlaytimeAtLoad or not stats.LoadTime then
		return math.huge
	end

	const playtime = stats.PlaytimeAtLoad
		+ (stats.OfflineProgressTime or 0)
		+ (workspace:GetServerTimeNow() - stats.LoadTime)
	return math.max(order.Count * recipe.Time - (playtime - order.StartTime), 0)
end

const function pick(amount: number): (string?, number)
	const data = Remotes.Cache()
	return Core.PickRecipe(Recipes, data.Eggs, function(recipe: Types.BlenderRecipe)
		return Remotes.StatTools.CheckReqs(data, recipe.Requirements)
	end, amount)
end

const function Wait(quest: Types.ActionQuest): number
	const amount = Core.Remaining(quest)
	if amount < 1 then
		return 30
	end

	const left = order_left()
	if left then
		--an unfinished order is never stopped
		return if left > 0 then left + 1 else 0
	end
	return if pick(amount) then 0 else 60
end

const function Run(quest: Types.ActionQuest): Types.QuestActionResult
	const _, platform = Game.GetToy("Blender")
	if not platform then
		return "failed"
	end

	const console = assert(State.Console)
	console.Status(true, "Auto Quest: Going to the Blender")

	if not Movement.Move(platform.Position, "Blender") then
		return if Game.Stopped() then "cancelled" else "failed"
	end

	local amount = Core.Remaining(quest)
	const left = order_left()

	if left == 0 then
		--this is also how the menu takes the items of a finished order
		Game.Event.BlenderCommand("StopOrder")
		Game.Stats().BlenderState = nil
		task.wait(1)

		--the finished order may have been enough
		Quests.Refresh()
		amount = 0
		for _, other in Quests.State.Priority :: { any } do
			if other.Type == "Craft" then
				amount = math.max(amount, Core.Remaining(other))
			end
		end
	elseif left then
		return "ok"
	end

	if Game.Stopped() then
		return "cancelled"
	elseif amount < 1 then
		return "ok"
	end

	const recipe, count = pick(amount)
	if not recipe or count < 1 then
		return "failed"
	end

	console.Log(`Auto Quest: Crafting {count} {recipe}`, State.QuestNote or "")
	const order = Game.Event.BlenderCommand("PlaceOrder", { Recipe = recipe, Count = count })
	if type(order) ~= "table" then
		return "failed"
	end

	Game.Stats().BlenderState = order
	return "ok"
end

return {
	Recipes = Recipes,
	OrderLeft = order_left,

	Moves = true,
	Wait = Wait,
	Run = Run,
}
