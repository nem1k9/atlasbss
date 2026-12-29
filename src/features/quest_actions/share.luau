const Types = require("@s/types")
const State = require("@s/state")
const Remotes = require("@s/remotes")
const Field = require("@s/movement/field")
const FieldAvailable = require("@s/features/field_available")
const Farm = require("@s/tasks").Farm

const Services = require("@s/services")
const Players = Services.Players
const Player = Services.LocalPlayer
const Heartbeat = Services.RunService.Heartbeat

const Core = require("@s/features/quest_actions/core")
const Game = require("@s/features/quest_actions/game")

const NAME = "Jelly Beans"
const COOLDOWN = 30
const WALK_SECONDS = 45
const COLLECT_SECONDS = 10
--the beans land around the player
const NEAR = 60
const MAX_WASTED = 3

local wasted = 0

--- A bean only counts when another player collects it, so look for a field with someone in it
const function find_field(only: string?): string?
	const pos = State.Root.Position
	local best: string?
	local bestd = math.huge

	for _, player in Players:GetPlayers() do
		const root = if player ~= Player and player.Character
			then player.Character:FindFirstChild("HumanoidRootPart")
			else nil
		if not root or not root:IsA("BasePart") then
			continue
		end

		const field = Field.Find(root.Position)
		const distance = (root.Position - pos).Magnitude
		if field and distance < bestd and (not only or field == only) and FieldAvailable(field) then
			best, bestd = field, distance
		end
	end

	return if only and bestd > NEAR then nil else best
end

const function Wait(quest: Types.ActionQuest, data: Types.ClientStatCache): number
	if Core.Remaining(quest) < 1 or Game.Owned("JellyBeans") < 1 then
		return 30
	end

	const last = data.PlayerActiveTimes[NAME]
	const cooldown = if last then COOLDOWN + 0.5 - (workspace:GetServerTimeNow() - last) else 0
	if cooldown > 0 then
		return cooldown
	end
	return if find_field() then 0 else 15
end

--- Farms until `done`, returns false if it was stopped or took too long
const function farm_until(seconds: number, done: () -> boolean): boolean
	const start = os.clock()
	while not done() do
		if os.clock() - start > seconds then
			return false
		end

		--Farm clears the context, so a cancel has to be seen first
		Heartbeat:Wait()
		if Game.Stopped() then
			return false
		end

		Farm({ IgnoreConvert = true, IgnoreSprinklers = true, IgnoreMats = true })
		if Game.Stopped() then
			return false
		end
	end
	return true
end

const function Run(_quest: Types.ActionQuest): Types.QuestActionResult
	const field = find_field()
	if not field then
		return "failed"
	end

	const console = assert(State.Console)
	console.Status(true, "Auto Quest: Sharing Jelly Beans in", field)
	Field.Set(field)

	const near = farm_until(WALK_SECONDS, function()
		return Field.Find(State.Root.Position) == field and find_field(field) ~= nil
	end)
	if Game.Stopped() then
		return "cancelled"
	elseif not near then
		return "failed"
	end

	const function shared(): number
		return Game.Stats().Totals.SharedJellyBeans or 0
	end

	const before = shared()
	Remotes.Event.PlayerActivesCommand({ Name = NAME })
	Remotes.Cache().PlayerActiveTimes[NAME] = workspace:GetServerTimeNow()

	--stay for a moment so the beans get collected
	farm_until(COLLECT_SECONDS, function()
		return shared() > before
	end)

	if shared() > before then
		wasted = 0
	elseif Game.Stopped() then
		return "cancelled"
	else
		wasted += 1
		if wasted >= MAX_WASTED then
			wasted = 0
			return "failed"
		end
	end
	return "ok"
end

return {
	Moves = true,
	Wait = Wait,
	Run = Run,
}
