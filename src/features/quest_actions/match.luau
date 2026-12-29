const Types = require("@s/types")
const StateConfig = require("@s/core/config").State
const Player = require("@s/services").LocalPlayer
const Toys = require("@s/features/toys")

const Core = require("@s/features/quest_actions/core")
const Game = require("@s/features/quest_actions/game")

const MinigameLayer = Player.PlayerGui.ScreenGui.MinigameLayer
const MAX_HONEY_SHARE = 0.01

--cheapest first
const GAMES = {
	"Memory Match",
	"Mega Memory Match",
	"Extreme Memory Match",
	"Night Memory Match",
	"Winter Memory Match",
}

const function can_pay(name: string, toy: Instance): boolean
	--it costs snowflakes
	if name == "Winter Memory Match" then
		return StateConfig.memorymatch_winter
	end

	const cost = toy:FindFirstChild("CostAmount")
	return cost ~= nil and cost:IsA("ValueBase") and (cost :: any).Value <= Game.Stats().Honey * MAX_HONEY_SHARE
end

const function find(data: Types.ClientStatCache): (string?, Types.Toy?, number)
	local shortest = 60
	for _, name in GAMES do
		const toy, platform = Game.GetToy(name)
		if not toy or not platform or not can_pay(name, toy) then
			continue
		end

		const cooldown = Toys.GetCooldown(name, toy, data)
		if cooldown <= 0 then
			return name, { Instance = toy, Position = platform.Position }, 0
		end
		shortest = math.min(shortest, cooldown)
	end
	return nil, nil, shortest
end

const function Wait(quest: Types.ActionQuest, data: Types.ClientStatCache): number
	if Core.Remaining(quest) < 1 or MinigameLayer.Visible then
		return 5
	end
	const _, _, cooldown = find(data)
	return cooldown
end

const function Run(_quest: Types.ActionQuest, data: Types.ClientStatCache): Types.QuestActionResult
	const name, toy = find(data)
	if not name or not toy then
		return "failed"
	end

	const before = Game.Stats().Totals.ToyUses[name] or 0
	--the menus task plays it once it's open
	Toys.DoToy(name, toy)

	if Game.Stopped() then
		return "cancelled"
	end

	return if MinigameLayer.Visible or (Game.Stats().Totals.ToyUses[name] or 0) > before then "ok" else "failed"
end

return {
	Moves = true,
	Wait = Wait,
	Run = Run,
}
