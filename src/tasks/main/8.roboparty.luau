const Manager = require("@s/core/manager")
const QuestNote = require("@s/features/quest_note")
const Config = require("@s/core/config")
const StateConfig = Config.State
const State = require("@s/state")
const Context = State.Context

const Services = require("@s/services")
const WaitWhile = Services.WaitWhile

const Remotes = require("@s/remotes")
const Movement = require("@s/movement")
const GetPath = require("@s/movement/pathfinding").GetPath

const Fight = require("@s/features/boss_fight")
const PartyMobs = require("@s/features/party_mobs")
const ToyButton = require("@s/features/toy_button")
const QuestMobs = require("@s/features/quest_mobs")

const TOY = "Robo Party Cake"
const CHECK_SECONDS = 2
const SPAWN_CHECK_SECONDS = 30
const RETRY_SECONDS = 300
const PARTY_SECONDS = 200
const MOB_SECONDS = 45
const DIED_SECONDS = 60
--start the fight from here, the last part is walked in a straight line
const NEAR = 25
--they hit within 4 studs, the bees attack them within 28
const KEEP = 10
const REACH = 22
const AREA = 60

local next_check, next_spawn = 0, 0
--the ones we could not reach or kill
const skipped: { [BasePart]: number? } = setmetatable({}, { __mode = "k" }) :: any

const function find(): PartyMobs.PartyMob?
	const now = os.clock()
	const blacklist: { [string]: boolean? } = StateConfig.roboparty_mobs_bl :: any
	for _, mob in PartyMobs() do
		if (not StateConfig.roboparty or blacklist[mob.Name]) and not QuestMobs.Wanted(mob.Name) then
			continue
		end
		if (skipped[mob.Root] or 0) < now then
			return mob
		end
	end
	return nil
end

--- False when it can't be reached.
const function approach(root: BasePart): boolean
	const pos = root.Position
	if (State.Root.Position - pos).Magnitude <= NEAR then
		return true
	end

	--walking without a path would reset the character
	const path = GetPath(State.Root.Position, pos, StateConfig.cannon, StateConfig.jump_shortcuts)
	if not path then
		return false
	end
	Movement.Move(pos, "Robo Party", path)
	--it moves around, so being close is enough
	return root.Parent ~= nil and (State.Root.Position - root.Position).Magnitude <= NEAR + 20
end

const function party()
	const console = assert(State.Console)
	console.Status(nil, "Robo Party")
	const start = os.clock()
	local killed = 0

	while os.clock() - start < PARTY_SECONDS do
		const mob = find()
		if not mob then
			break
		end

		const root = mob.Root
		QuestNote.Find({ "Mob" }, { mob.Name })
		console.Status(nil, "Killing", mob.Name)
		const reached = approach(root)
		if State.Humanoid.Health <= 0 or Fight.Stopped() then
			return
		elseif not reached then
			skipped[root] = os.clock() + (if root.Parent then MOB_SECONDS else 1)
			continue
		end

		const result = Fight.Run({
			Center = root.Position,
			Size = Vector3.new(AREA, 0, AREA),
			Threats = function()
				const list: { Fight.Threat } = {}
				if root.Parent then
					table.insert(list, { Root = root, Keep = KEEP })
				end
				for _, other in PartyMobs() do
					if other.Root ~= root and other.Distance < AREA then
						table.insert(list, { Root = other.Root, Keep = KEEP })
					end
				end
				return list
			end,
			Reach = REACH,
			Done = function()
				return not root:IsDescendantOf(workspace)
			end,
			MaxSeconds = MOB_SECONDS,
			EmptySeconds = 1,
			Material = "Robo Party",
		})

		if result == "cancelled" then
			return
		elseif result == "died" then
			next_check = os.clock() + DIED_SECONDS
			console.Warn("Died in the Robo Party")
			return
		elseif result == "done" or result == "empty" then
			killed += 1
		else
			skipped[root] = os.clock() + MOB_SECONDS
		end
	end

	if killed > 0 then
		console.Log("Killed", killed, "Robo Party robots")
		const pos = State.Root.Position
		Fight.Collect(pos, Vector3.new(AREA, 0, AREA), 10, 2)
	end
end

const function spawn_party()
	const cooldown = ToyButton.Cooldown(TOY)
	if cooldown > 0 then
		next_spawn = os.clock() + math.clamp(cooldown, SPAWN_CHECK_SECONDS, 300)
		return false
	end

	const console = assert(State.Console)
	console.Status(nil, "Starting a Robo Party")
	if not ToyButton.Use(TOY) then
		if not Context.Cancelled then
			next_spawn = os.clock() + RETRY_SECONDS
		end
		return true
	end

	next_spawn = os.clock() + SPAWN_CHECK_SECONDS
	if StateConfig.roboparty then
		WaitWhile(function()
			return not Fight.Stopped() and find() == nil
		end, 10)
	end
	return true
end

Manager.Add("roboparty", function()
	const now = os.clock()
	if now < next_check then
		return true
	end
	next_check = now + CHECK_SECONDS

	if Remotes.IsRbcRound() then
		return true
	end

	if find() then
		party()
		return false
	end

	if StateConfig.roboparty_spawn and now >= next_spawn and spawn_party() then
		next_check = 0
		return false
	end
	return true
end, nil, { "Passive" })

const function refresh()
	next_check, next_spawn = 0, 0
	Manager.Cancel(
		"roboparty",
		Remotes.IsBeesmas and (StateConfig.roboparty or StateConfig.roboparty_spawn or QuestMobs.Possible()),
		State.Task1,
		"Cancelled",
		true
	)
end

refresh()
QuestMobs.OnToggle(refresh)
for _, id in { "roboparty", "roboparty_spawn", "roboparty_mobs_bl" } do
	Config.OnChange(id, refresh)
end

return nil
