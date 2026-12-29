const Types = require("@s/types")
const State = require("@s/state")
const Remotes = require("@s/remotes")
const Field = require("@s/movement/field")
const Player = require("@s/services").LocalPlayer

const Core = require("@s/features/quest_actions/core")
const Game = require("@s/features/quest_actions/game")

--the time the server gets to count a use
const CONFIRM_SECONDS = 6

--- "Field" items only work while standing in a field.
--- Waxes change the stats of a beequip and drives only work in rbc, so both are missing on purpose
const ITEMS: { [string]: ("Any" | "Field" | "Pollen")? } = {
	Snowflake = "Any",
	Stinger = "Any",
	FieldDice = "Any",
	SmoothDice = "Any",
	LoadedDice = "Field",
	Whirligig = "Any",
	RedExtract = "Any",
	BlueExtract = "Any",
	Oil = "Any",
	Enzymes = "Any",
	Glue = "Any",
	TropicalDrink = "Any",
	PurplePotion = "Any",
	SuperSmoothie = "Any",
	MarshmallowBee = "Any",

	Gumdrops = "Field",
	Coconut = "Field",
	CloudVial = "Field",
	Glitter = "Field",
	MagicBean = "Field",
	BloomShaker = "Field",

	["Micro-Converter"] = "Pollen",
}

const pending: { [string]: { Uses: number, Time: number }? } = {}

const function count_uses(item: string): number
	return Game.Stats().Totals.EggUses[item] or 0
end

const function Wait(quest: Types.ActionQuest): number
	const item = quest.Item
	const kind = if item then ITEMS[item] else nil
	const def = if item then Game.EggTypes[item] else nil
	const active = if def then def.PlayerActive else nil

	if not item or not kind or not def or not active or Core.Remaining(quest) < 1 or Game.Owned(item) < 1 then
		return 30
	end

	--the last use has to be counted first, otherwise one too many could be used
	const last = pending[item]
	if last and count_uses(item) <= last.Uses then
		return if os.clock() - last.Time > CONFIRM_SECONDS then 0 else 0.5
	end

	if def.RBCDisable and Game.InChallengeRound() then
		return 30
	elseif kind == "Field" and not Field.Find(State.Root.Position) then
		return 1
	elseif kind == "Pollen" and Player.CoreStats.Pollen.Value <= 0 then
		return 5
	end

	const used = Remotes.Cache().PlayerActiveTimes[active.Name]
	return if used then math.max((active.Cooldown or 0) + 0.5 - (workspace:GetServerTimeNow() - used), 0) else 0
end

const function Run(quest: Types.ActionQuest): Types.QuestActionResult
	const item = assert(quest.Item)
	const last = pending[item]
	pending[item] = nil

	if last and count_uses(item) <= last.Uses then
		return "failed"
	end

	const name = assert(assert(Game.EggTypes[item]).PlayerActive).Name
	const console = assert(State.Console)
	console.Log("Auto Quest: Using", name, State.QuestNote or "")

	pending[item] = { Uses = count_uses(item), Time = os.clock() }
	Remotes.Event.PlayerActivesCommand({ Name = name :: any })
	Remotes.Cache().PlayerActiveTimes[name] = workspace:GetServerTimeNow()
	return "ok"
end

return {
	Wait = Wait,
	Run = Run,
}
