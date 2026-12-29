const Manager = require("@s/core/manager")
const QuestNote = require("@s/features/quest_note")
const Config = require("@s/core/config")
const StateConfig = Config.State

const State = require("@s/state")
const Context = State.Context

const Services = require("@s/services")
const RunService = Services.RunService
const Player = Services.LocalPlayer

const Fireflies = require("@s/listeners/state").Items.Firefly
const Field = require("@s/movement/field")
const Farm = require("@s/tasks").Farm
const Happenings = require("@s/features/happenings")

--they fly away when someone gets close
const REACH = 4
const CHASE_SECONDS = 6
const IGNORE_SECONDS = 5
const GONE_SECONDS = 4
const LOOT_RANGE = 25
const WALK_FAILS = 3
const RETRY_SECONDS = 120

const ignored: { [BasePart]: number? } = setmetatable({}, { __mode = "k" }) :: any
local fails = 0
local retry_at = 0

const function stopped(): boolean
	return Context.Cancelled == true or not State.Active or not StateConfig.autofarm
end

const function find_nearest(field: string): BasePart?
	const pos = State.Root.Position
	const now = os.clock()
	local nearest: BasePart?
	local nearestd = math.huge

	for firefly in Fireflies do
		if firefly.Parent and now >= (ignored[firefly] or 0) and Field.Find(firefly.Position) == field then
			const dx, dz = firefly.Position.X - pos.X, firefly.Position.Z - pos.Z
			const distance = dx * dx + dz * dz
			if distance < nearestd then
				nearest, nearestd = firefly, distance
			end
		end
	end
	return nearest
end

--- Follows a firefly until it's reached, it leaves the field or time runs out
const function chase(firefly: BasePart, field: string): boolean
	const humanoid = State.Humanoid
	const root = State.Root
	const start = os.clock()

	while os.clock() - start < CHASE_SECONDS and firefly.Parent and humanoid.Health > 0 and not stopped() do
		const target = firefly.Position
		if Field.Find(target) ~= field then
			return false
		end

		const dx, dz = target.X - root.Position.X, target.Z - root.Position.Z
		if dx * dx + dz * dz < REACH * REACH then
			return true
		end

		humanoid:Move(Vector3.new(dx, 0, dz).Unit, false)
		RunService.PreRender:Wait()
	end
	return false
end

Manager.Add("fireflies", function()
	if not next(Fireflies) or os.clock() < retry_at or not Happenings.IsWanted("Fireflies") then
		return true
	end

	const field = Happenings.FireflyField()
	if not field then
		return true
	end

	const console = assert(State.Console)
	QuestNote.Find({ "Fireflies" })
	console.Status(nil, "Chasing fireflies in", field)
	Field.Set(field)
	local last_seen = os.clock()

	while os.clock() - last_seen < GONE_SECONDS and Happenings.IsWanted("Fireflies") do
		--sparkles and tokens they leave behind, also walks to the field and converts
		Farm({
			Origin = State.Root.Position,
			Range = LOOT_RANGE,
			Loot = true,
			Loot2 = true,
			IgnoreFlower = true,
			IgnoreMats = true,
			IgnoreSprinklers = true,
		})

		if State.Humanoid.Health <= 0 then
			Player.CharacterAdded:Wait()
			task.wait(1)
			return false
		elseif stopped() then
			return false
		end

		if Field.Find(State.Root.Position) ~= field then
			fails += 1
			if fails >= WALK_FAILS then
				fails = 0
				retry_at = os.clock() + RETRY_SECONDS
				return false
			end
			RunService.Heartbeat:Wait()
			continue
		end
		fails = 0

		const firefly = find_nearest(field)
		if firefly then
			last_seen = os.clock()
			--reached or not, the others are next
			ignored[firefly] = os.clock() + if chase(firefly, field) then 1 else IGNORE_SECONDS
		else
			RunService.Heartbeat:Wait()
		end

		if stopped() then
			return false
		end
	end
	return false
end, nil, { "Passive" })

Manager.EnabledTasks.fireflies = true

Config.OnChange("fireflies", function()
	const task1 = State.Task1
	if task1 and task1.Name == "fireflies" then
		Context.Cancelled = true
	end
end)

return nil
