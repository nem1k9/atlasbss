const Types = require("@s/types")
const State = require("@s/state")
const Remotes = require("@s/remotes")
const Movement = require("@s/movement")

const Services = require("@s/services")
const WaitWhile = Services.WaitWhile
const ShrineCooldown = Services.ReplicatedStorage:FindFirstChild("WindShrineCooldown")

const Core = require("@s/features/quest_actions/core")
const Game = require("@s/features/quest_actions/game")

const function time_left(data: Types.ClientStatCache): number
	const last = data.SystemTimes.WindShrine
	const cooldown = if ShrineCooldown and ShrineCooldown:IsA("ValueBase") then (ShrineCooldown :: any).Value else 3600
	return if last then math.max(cooldown - (workspace:GetServerTimeNow() - last), 0) else 0
end

const function donated(item: string): number
	const shrine = Game.Stats().WindShrine
	return if shrine then shrine.Donations[item] or 0 else 0
end

const function Wait(quest: Types.ActionQuest, data: Types.ClientStatCache): number
	const item = quest.Item
	const def = if item then Game.EggTypes[item] else nil

	if not item or not def or not def.DonatableToWindShrine or Core.Remaining(quest) < 1 or Game.Owned(item) < 1 then
		return 30
	end
	return time_left(data)
end

const function Run(quest: Types.ActionQuest): Types.QuestActionResult
	const item = assert(quest.Item)
	const shrine = workspace.NPCs:FindFirstChild("Wind Shrine")
	const platform = if shrine then shrine:FindFirstChild("Platform") else nil
	if not platform or not platform:IsA("BasePart") then
		return "failed"
	end

	const console = assert(State.Console)
	const name = assert(Game.EggTypes[item]).DisplayName
	console.Status(true, "Auto Quest: Going to the Wind Shrine")

	if not Movement.Move(platform.Position, "Wind Shrine") then
		return if Game.Stopped() then "cancelled" else "failed"
	end

	--someone may have used the item or donated on the way
	const amount = math.min(Core.Remaining(quest), Game.Owned(item))
	if amount < 1 or time_left(Remotes.Cache()) > 0 then
		return "ok"
	end

	const before = donated(item)
	console.Log(`Auto Quest: Donating {amount} {name} to the Wind Shrine`, State.QuestNote or "")
	Game.Event.WindShrineDonation(item, amount)
	--the game sends this when the dialog closes
	Game.Event.WindShrineTrigger()

	return if WaitWhile(function()
			return time_left(Remotes.Cache()) <= 0 and donated(item) <= before
		end, 5)
		then "ok"
		else "failed"
end

return {
	Moves = true,
	Wait = Wait,
	Run = Run,
}
