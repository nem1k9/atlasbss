const Manager = require("@s/core/manager")
const QuestNote = require("@s/features/quest_note")
const Config = require("@s/core/config")
const StateConfig = Config.State

const State = require("@s/state")
const Context = State.Context

const Services = require("@s/services")
const RunService = Services.RunService
const Player = Services.LocalPlayer

const Items = require("@s/listeners/state").Items
const Field = require("@s/movement/field")
const Farm = require("@s/tasks").Farm
const Loot = require("@s/features/loot")
const QuestMobs = require("@s/features/quest_mobs")

const FIELD = "Mountain Top Field"
const DESPAWN_SECONDS = 15 * 60
--it comes at the start of every hour
const HOUR_SECONDS = 3600
const LATE_SECONDS = 90
const MIN_BEES = 25
const MAX_DEATHS = 3

local seen: Model?
local seen_at = 0
local deaths = 0
local prepared_hour = 0

const function since_hour(): number
	return workspace:GetServerTimeNow() % HOUR_SECONDS
end

--Mondo leaves after 15 minutes; "mondo_time" is how many minutes are left when we go
const function due(mondo: Model): boolean
	if seen ~= mondo then
		seen = mondo
		--it may have been here for a while when we join
		const age = since_hour()
		seen_at = os.clock() - (if age < DESPAWN_SECONDS then age else 0)
		deaths = 0
	end
	return DESPAWN_SECONDS - (os.clock() - seen_at) <= StateConfig.mondo_time * 60
end

const function wanted(): boolean
	return StateConfig.mondo or QuestMobs.Wanted("Mondo Chick")
end

const function stopped(): boolean
	return Context.Cancelled == true or not State.Active or not StateConfig.autofarm
end

const function respawn()
	Player.CharacterAdded:Wait()
	task.wait(1)
end

--going early only makes sense when we kill it right after it comes
const function should_prepare(): boolean
	if not StateConfig.mondo_prep or StateConfig.mondo_time < DESPAWN_SECONDS / 60 then
		return false
	end
	const hour = math.ceil(workspace:GetServerTimeNow() / HOUR_SECONDS)
	return HOUR_SECONDS - since_hour() <= StateConfig.mondo_prep_time and prepared_hour ~= hour
end

--- Farms on the field until it comes; false when interrupted.
const function prepare(): boolean
	prepared_hour = math.ceil(workspace:GetServerTimeNow() / HOUR_SECONDS)
	const console = assert(State.Console)
	QuestNote.Find({ "Mob" }, { "Mondo Chick" })
	console.Status(nil, "Waiting for Mondo Chick")
	Field.Set(FIELD)

	const start = os.clock()
	while not Items.Mondo and os.clock() - start < StateConfig.mondo_prep_time + LATE_SECONDS do
		RunService.Heartbeat:Wait()
		if State.Humanoid.Health == 0 then
			respawn()
			return false
		elseif stopped() then
			return false
		end

		Farm({ IgnoreConvert = true })
		--the listener cancels when it comes
		if Context.Cancelled and not Items.Mondo then
			return false
		end
	end
	return true
end

Manager.Add("mondo", function()
	if State.Bees < MIN_BEES or not wanted() then
		return true
	end

	const mondo = Items.Mondo
	if not mondo then
		if should_prepare() then
			prepare()
			return false
		end
		return true
	end

	if not mondo.Parent or not due(mondo) or deaths >= MAX_DEATHS then
		return true
	end

	const console = assert(State.Console)
	QuestNote.Find({ "Mob" }, { "Mondo Chick" })
	console.Status(nil, "Killing Mondo Chick")
	Field.Set(FIELD)

	while mondo.Parent and RunService.Heartbeat:Wait() do
		if State.Humanoid.Health == 0 then
			deaths += 1
			console.Warn(
				if deaths < MAX_DEATHS then "Died to Mondo Chick" else "Died to Mondo Chick too often, leaving it alone"
			)
			respawn()
			return false
		end

		--Farm clears the context, so a cancel that came during the wait has to be seen first
		if stopped() then
			return false
		end

		Farm({ IgnoreConvert = true })
		if Context.Cancelled and State.Humanoid.Health > 0 then
			return false
		end
	end

	--it also disappears when nobody kills it in time
	if os.clock() - seen_at < DESPAWN_SECONDS - 5 then
		console.Log("Mondo Chick is dead")
		if StateConfig.mondo_loot then
			Loot(FIELD, 40, 4)
		end
	end
	return false
end, nil, { "Passive" })

const function refresh()
	Manager.Cancel("mondo", StateConfig.mondo or QuestMobs.Possible(), State.Task1, "Cancelled", true)
end

refresh()
for _, id in { "mondo", "mondo_time", "mondo_prep", "mondo_prep_time" } do
	Config.OnChange(id, refresh)
end
QuestMobs.OnToggle(refresh)

return nil
