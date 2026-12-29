const Manager = require("@s/core/manager")
const QuestNote = require("@s/features/quest_note")
const Config = require("@s/core/config")
const StateConfig = Config.State
const State = require("@s/state")
const Context = State.Context

const Services = require("@s/services")
const WaitWhile = Services.WaitWhile

const Remotes = require("@s/remotes")
const Snowbears = require("@s/listeners/state").Items.Snowbear
const Field = require("@s/movement/field")

const Fight = require("@s/features/boss_fight")
const ToyButton = require("@s/features/toy_button")
const QuestMobs = require("@s/features/quest_mobs")

const TOY = "Snowbear"
--it comes down in the middle of this field
const FIELD = "Spider Field"
const CHECK_SECONDS = 10
const RETRY_SECONDS = 300
const SPAWN_SECONDS = 12
const LIFE_SECONDS = 60

local next_check = 0

const function find_bear(): BasePart?
	const pos = State.Root.Position
	local nearest: BasePart?
	local nearestd = math.huge
	for model in Snowbears do
		const root = if model:IsA("Model") and model.Parent then Fight.RootOf(model) else nil
		const humanoid = if root then model:FindFirstChildOfClass("Humanoid") else nil
		if root and not (humanoid and humanoid.Health <= 0) then
			const distance = (root.Position - pos).Magnitude
			if distance < nearestd then
				nearest, nearestd = root, distance
			end
		end
	end
	return nearest
end

const function kills(): number
	const totals = (Remotes.Cache() :: any).Totals
	return totals and totals.Kills and totals.Kills.Snowbear or 0
end

Manager.Add("snowbear", function()
	const now = os.clock()
	if now < next_check then
		return true
	end
	next_check = now + CHECK_SECONDS

	if not StateConfig.snowbear and not QuestMobs.Find(nil, "Snowbear") or not Field.FieldNames[FIELD] then
		return true
	end

	const zone = workspace.FlowerZones:FindFirstChild(FIELD)
	if Remotes.IsRbcRound() or not zone or not zone:IsA("BasePart") then
		return true
	end

	const cooldown = ToyButton.Cooldown(TOY)
	if cooldown > 0 then
		next_check = now + math.clamp(cooldown, CHECK_SECONDS, 60)
		return true
	end

	const console = assert(State.Console)
	const before = kills()
	QuestNote.Find({ "Snowbear" })
	console.Status(nil, "Summoning a Snowbear")

	if not ToyButton.Use(TOY) then
		if not Context.Cancelled then
			next_check = os.clock() + RETRY_SECONDS
		end
		return false
	end

	Field.Set(FIELD)
	WaitWhile(function()
		return not Fight.Stopped() and find_bear() == nil
	end, SPAWN_SECONDS)

	if Fight.Stopped() then
		return false
	elseif not find_bear() then
		console.Warn("The Snowbear did not come")
		next_check = os.clock() + RETRY_SECONDS
		return false
	end

	console.Status(nil, "Killing the Snowbear")
	const start = os.clock()
	const size = zone.Size
	const result = Fight.Run({
		Center = zone.Position,
		Size = Vector3.new(size.X - 14, 0, size.Z - 14),
		Threats = function()
			const root = find_bear()
			return if root then { { Root = root, Keep = 17 } } else {}
		end,
		--the bees only attack it from close by
		Reach = 22,
		Done = function()
			return kills() > before
		end,
		MaxSeconds = LIFE_SECONDS + 5,
		EmptySeconds = 2,
		Material = "Snowbear",
	})

	if result == "died" then
		console.Warn("Died to the Snowbear")
	elseif result == "done" then
		console.Log("Killed the Snowbear in", math.floor(os.clock() - start), "seconds")
		Fight.Collect(zone.Position, size, 25, 3)
	elseif result ~= "cancelled" then
		console.Warn("The Snowbear got away")
	end
	return false
end, nil, { "Passive" })

const function refresh()
	next_check = 0
	Manager.Cancel(
		"snowbear",
		Remotes.IsBeesmas and (StateConfig.snowbear or StateConfig.quest_enabled),
		State.Task1,
		"Cancelled",
		true
	)
end

refresh()
Config.OnChange("snowbear", refresh)
Config.Subscribe("quest_enabled", refresh)

return nil
