const Types = require("@s/types")
const State = require("@s/state")
const QuestNote = require("@s/features/quest_note")
const StateConfig = require("@s/core/config").State
const Remotes = require("@s/remotes")
const Quests = require("@s/features/quests")
const Equipment = require("@s/features/equipment")
const Field = require("@s/movement/field")
const FieldAvailable = require("@s/features/field_available")
const WaitWhile = require("@s/services").WaitWhile

const Core = require("@s/features/quest_actions/core")
const Game = require("@s/features/quest_actions/game")

--the quest is left alone for a while if it makes no progress
const STALL_SECONDS = 600
const STALL_COOLDOWN = 3600
const EQUIP_COOLDOWN = 300

--- The collector from before the quest
local previous: string?
local current: string?
local last_amount, last_progress = math.huge, 0
const blocked_until: { [string]: number? } = {}

const function equipped(): string
	return Game.Stats().EquippedCollector
end

const function owns(tool: string): boolean
	return table.find(Remotes.Cache().Collectors, tool) ~= nil
end

const function find_quest(): Types.ActionQuest?
	if not StateConfig.quest_enabled or not StateConfig.quest_tools then
		return nil
	end

	for _, item in Quests.State.Priority :: { any } do
		const quest: Types.ActionQuest = item
		const tool = quest.Tool
		if
			quest.Type == "Tool"
			and tool
			and (blocked_until[tool] or 0) <= os.clock()
			and owns(tool)
			--it has to be possible to switch in both directions
			and (equipped() == tool or Equipment.CanEquip(tool) and Equipment.CanEquip(equipped()))
		then
			return quest
		end
	end
	return nil
end

const function get_field(tool: string): string?
	const collector = (Remotes.Collectors :: any)[tool]
	const powers = if collector then collector.Powers else nil

	local field: string
	local list: { string }
	if powers and powers.Blue > powers.Red and powers.Blue > powers.White then
		field, list = StateConfig.quest_best_blue_field, Field.ListBlue()
	elseif powers and powers.Red > powers.Blue and powers.Red > powers.White then
		field, list = StateConfig.quest_best_red_field, Field.ListRed()
	else
		field, list = StateConfig.quest_best_white_field, Field.ListWhite()
	end

	if FieldAvailable(field) then
		return field
	end
	for i = #list, 1, -1 do
		if FieldAvailable(list[i]) then
			return list[i]
		end
	end
	return nil
end

--- Returns false if it was cancelled
const function switch(tool: string): boolean
	if equipped() == tool then
		return true
	end
	if not Equipment.Equip(tool) then
		return false
	end

	WaitWhile(function()
		return equipped() ~= tool and not Game.Stopped()
	end, 2)
	return not Game.Stopped()
end

const function restore(): boolean
	const old = previous
	current = nil

	if not old then
		return true
	elseif not switch(old) then
		return false
	end

	--a failed switch is tried again
	if equipped() == old then
		previous = nil
	end
	return true
end

--- Stays true after the quest until the old collector is back
const function Active(): boolean
	return StateConfig.quest_enabled and StateConfig.quest_tools or previous ~= nil
end

const function Run(): boolean | string
	Quests.Refresh()

	const quest = find_quest()
	const tool = if quest then quest.Tool else nil
	const field = if tool then get_field(tool) else nil
	if not quest or not tool or not field then
		return restore()
	end

	if equipped() ~= tool then
		--saved first, a switch can be cancelled after the server did it
		previous = previous or equipped()
		if not switch(tool) then
			return false
		elseif equipped() ~= tool then
			blocked_until[tool] = os.clock() + EQUIP_COOLDOWN
			return restore()
		end
	end

	const amount = Core.Remaining(quest)
	if current ~= tool or amount < last_amount then
		last_progress = os.clock()
	elseif os.clock() - last_progress > STALL_SECONDS then
		blocked_until[tool] = os.clock() + STALL_COOLDOWN
		return restore()
	end
	current, last_amount = tool, amount

	if field ~= State.FieldName then
		Field.Set(field, true, true)
	end

	--these belong to the quest that the quests task farmed before
	table.clear(Quests.State.Tasks)
	Quests.State.Current = nil

	const console = assert(State.Console)
	QuestNote.Set({ quest })
	console.Status(true, `Auto Quest: Collecting pollen with {tool} in {field}`)
	return "farm"
end

return {
	Active = Active,
	Run = Run,
}
