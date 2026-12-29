const Types = require("@s/types")
const State = require("@s/state")

const Core = require("@s/features/quest_actions/core")
const Game = require("@s/features/quest_actions/game")

--- Quests for any treat get the cheapest one
const function get_treat(quest: Types.ActionQuest): string?
	const item = quest.Item or "Treat"
	const def = Game.EggTypes[item]
	--star and atomic treats are too valuable
	return if def and def.TreatValue and not def.AlwaysUse1 then item else nil
end

const function Wait(quest: Types.ActionQuest): number
	const item = get_treat(quest)
	return if item and Core.Remaining(quest) >= 1 and Game.Owned(item) >= 1 then 0 else 30
end

const function Run(quest: Types.ActionQuest): Types.QuestActionResult
	const item = assert(get_treat(quest))
	const console = assert(State.Console)
	console.Status(true, "Auto Quest: Feeding bees")

	if not Game.GoToHive() then
		return if Game.Stopped() then "cancelled" else "failed"
	end

	const cell = Core.FeedTarget(Core.Cells(Game.Stats().Honeycomb))
	const amount = math.min(Core.Remaining(quest), Game.Owned(item))
	if not cell or amount < 1 then
		return "failed"
	end

	console.Log(`Auto Quest: Feeding {amount} {item} to {cell.Bee.Type} Bee`, State.QuestNote or "")
	return if Game.UseOnCell(cell, item, amount) then "ok" else "failed"
end

return {
	Moves = true,
	Wait = Wait,
	Run = Run,
}
