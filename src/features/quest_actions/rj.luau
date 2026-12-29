const Types = require("@s/types")
const State = require("@s/state")
const StateConfig = require("@s/core/config").State

const Core = require("@s/features/quest_actions/core")
const Game = require("@s/features/quest_actions/game")

const ITEM = "RoyalJelly"
const MAX_PER_VISIT = 10

const function find_cell(): Types.HiveCell?
	const in_combo = Game.InHiveCombo()
	for _, cell in Core.Cells(Game.Stats().Honeycomb) do
		if Core.CanRJ(cell, StateConfig.quest_rj_bee_bl, in_combo) then
			return cell
		end
	end
	return nil
end

--- Checked before every jelly
const function allowed(): boolean
	--using a jelly would end the challenge
	return StateConfig.quest_rj and not Game.AutoJellyOn() and not Game.InChallenge()
end

const function Wait(quest: Types.ActionQuest): number
	if Core.Remaining(quest) < 1 or Game.Owned(ITEM) < 1 or not allowed() or not find_cell() then
		return 60
	end
	return 0
end

const function Run(quest: Types.ActionQuest): Types.QuestActionResult
	const console = assert(State.Console)
	console.Status(true, "Auto Quest: Using Royal Jelly")

	if not Game.GoToHive() then
		return if Game.Stopped() then "cancelled" else "failed"
	end

	for i = 1, math.min(Core.Remaining(quest), MAX_PER_VISIT) do
		if Game.Stopped() then
			return "cancelled"
		end

		--the jelly may have made something good, so look again every time
		const cell = if allowed() and Game.Owned(ITEM) >= 1 then find_cell() else nil
		if not cell then
			return if i > 1 then "ok" else "failed"
		end

		console.Log(`Auto Quest: Using Royal Jelly on {cell.Bee.Type} Bee`, State.QuestNote or "")
		if not Game.UseOnCell(cell, ITEM, 1) then
			return "failed"
		end
		task.wait(0.5)
	end
	return "ok"
end

return {
	Moves = true,
	Wait = Wait,
	Run = Run,
}
