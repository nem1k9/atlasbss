-- The game doesn't make honey for a hive that never had a bee, its button does nothing then.

const Game = require("@s/features/quest_actions/game")
const EmptyCell = require("@s/features/progression_core").EmptyCell

const EGG = "Basic"
-- every new hive starts with these
const FREE_CELLS = 25

--- If no bee was ever hatched, the same check as the one of the hive button
const function IsMissing(): boolean
	for _, amount in Game.Stats().Totals.EggUses or {} do
		if amount > 0 then
			return false
		end
	end
	return true
end

const function HasEgg(): boolean
	return Game.Owned(EGG) >= 1
end

--- Hatches one Basic Egg, only works next to the hive
const function Hatch(): boolean
	--an egg on a slot with a bee would replace it, so old stats aren't good enough here
	Game.UpdateStats()
	if not IsMissing() then
		return true
	end

	const stats = Game.Stats() :: any
	const x, y = EmptyCell(stats.Honeycomb or {}, stats.UnlockedCells or FREE_CELLS)
	if not x or not y or not HasEgg() then
		return false
	end
	return Game.UseOnCell({ X = x, Y = y } :: any, EGG, 1)
end

return {
	IsMissing = IsMissing,
	HasEgg = HasEgg,
	Hatch = Hatch,
	UpdateStats = Game.UpdateStats,
}
