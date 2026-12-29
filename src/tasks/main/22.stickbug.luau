const Types = require("@s/types")
const Manager = require("@s/core/manager")
const QuestNote = require("@s/features/quest_note")
const StateConfig = require("@s/core/config").State

const State = require("@s/state")
const Context = State.Context

const Services = require("@s/services")
const RunService = Services.RunService
const Player = Services.LocalPlayer

const Bugs = require("@s/listeners/state").Items.StickBug
const QuestWanted = require("@s/features/quests").State.Wanted

const Remotes = require("@s/remotes")
const OpenDialog = require("@s/features/npc_dialog")

const Field = require("@s/movement/field")
const FieldAvailable = require("@s/features/field_available")
const Farm = require("@s/tasks").Farm

const NAME = "Stick Bug"
const START_TAG = "StartFreeStickBugEvent"
const START_RETRY = 300
--its hits land at 15 studs
const BUG_RADIUS = 20
const NYMPH_RADIUS = 9
--it hops to another field when it levels up
const GONE_SECONDS = 15
const DIED_SECONDS = 20
--mobs that are too far away are kept up here
const HIDDEN_HEIGHT = 900

local next_start = 0
local retry_fight = 0

type Target = { Field: string }

const function is_nymph(mob: Instance): boolean
	return string.find(mob.Name, "Nymph", 1, true) ~= nil
end

const function get_root(mob: Instance): BasePart?
	const root = if mob.Parent then mob:FindFirstChild("HumanoidRootPart") else nil
	return if root and root:IsA("BasePart") then root else nil
end

--- The bug first, nymphs only when it isn't in a field
const function find_target(): Target?
	const start_pos = State.Root.Position
	local best: Target?
	local best_distance = math.huge

	for mob in Bugs do
		const root = get_root(mob)
		const field = if root then Field.Find(root.Position) else nil
		if not root or not field or not FieldAvailable(field) then
			continue
		end

		local distance = (root.Position - start_pos).Magnitude
		if is_nymph(mob) then
			distance += 10000
		end

		if distance < best_distance then
			best = { Field = field }
			best_distance = distance
		end
	end

	return best
end

--- The bug is only sent to players near it, "Lvl 6 at Strawberry Field" is always shown
const function find_announced(): Target?
	const infos = Player.PlayerGui.ScreenGui:FindFirstChild("ChallengeInfo")
	const box = if infos then infos:FindFirstChild("SBChallengeInfo") else nil
	const label = if box then box:FindFirstChild("TargetValue") else nil
	if not box or not box:IsA("GuiObject") or not box.Visible or not label or not label:IsA("TextLabel") then
		return nil
	end

	const field = string.match(label.Text, " at (.+)$")
	return if field and FieldAvailable(field) then { Field = field } else nil
end

const function get_circles(): Types.AvoidMap
	const circles: Types.AvoidMap = {}
	for mob in Bugs do
		const root = get_root(mob)
		if root and root.Position.Y < HIDDEN_HEIGHT then
			circles[root] = if is_nymph(mob) then NYMPH_RADIUS else BUG_RADIUS
		end
	end
	return circles
end

const function fight()
	const console = assert(State.Console)
	local last_seen = os.clock()
	local field: string?

	while os.clock() - last_seen < GONE_SECONDS do
		RunService.Heartbeat:Wait()

		--dying cancels too
		if State.Humanoid.Health <= 0 then
			retry_fight = os.clock() + DIED_SECONDS
			Player.CharacterAdded:Wait()
			task.wait(1)
			return
		elseif Context.Cancelled or not State.Active or not StateConfig.autofarm or not QuestWanted.StickBug then
			return
		end

		const target = find_target() or find_announced()
		if target then
			last_seen = os.clock()

			if target.Field ~= field then
				field = target.Field
				QuestNote.Find({ "Stick Bug" })
				console.Status(nil, "Fighting Stick Bug in", target.Field)
				Field.Set(target.Field)
			end
		end

		if field then
			Farm({
				Avoid = get_circles(),
				IgnoreConvert = true,
				IgnoreSprinklers = true,
				IgnoreMats = true,
			})
		end
	end
end

const function can_start(npc: any, data: Types.ClientStatCache): boolean
	--talking would open a quest or the present menu instead
	if Remotes.ResolveOverrideEvent(NAME) then
		return false
	end

	for _, event in npc.Events do
		if event.Type ~= "Options" then
			continue
		end

		for _, option in event.Options do
			if option.ActionTag == START_TAG then
				return Remotes.StatTools.CheckReqs(data, event.StartReqs)
					and Remotes.StatTools.CheckReqs(data, option.Requirements)
			end
		end
	end
	return false
end

Manager.Add("stickbug", function(context)
	if not QuestWanted.StickBug then
		Manager.EnabledTasks.stickbug = nil
		return true
	end

	const now = os.clock()
	if now >= retry_fight and (find_target() or find_announced()) then
		fight()
		return false
	end

	if now < next_start or next(Bugs) then
		return true
	end
	next_start = now + 30

	const npc = Remotes.NPCData[NAME]
	if not npc or not npc.Model or not can_start(npc, Remotes.Cache()) then
		return true
	end

	next_start = now + START_RETRY
	const console = assert(State.Console)
	QuestNote.Find({ "Stick Bug" })
	console.Status(nil, "Starting the Stick Bug challenge (free entry)")

	--paying with tickets is another option
	if OpenDialog(NAME, npc, "free entry") then
		task.wait(0.2)
	end

	--menus task will handle it
	return false
end, nil, { "Passive" })

return nil
