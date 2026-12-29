const Manager = require("@s/core/manager")
const Config = require("@s/core/config")
const StateConfig = Config.State

const State = require("@s/state")
const Field = require("@s/movement/field")
const FieldAvailable = require("@s/features/field_available")
const Guiding = require("@s/listeners/state").Items.Guiding

const STAR_NAME = "Guiding Star"

--- The current field wins, then the nearest one
const function find_field(): string?
	const start_pos = State.Root.Position
	local best: string?
	local bestd = math.huge

	for star, data in Guiding do
		if not star:IsA("BasePart") or not star.Parent then
			continue
		end

		--the star flies around but doesn't leave its field
		const pos = star.Position
		const field = data.Field or Field.Find(pos)
		data.Field = field

		if not field or StateConfig.guidingfieldsbl[field] or not FieldAvailable(field) then
			continue
		end

		const distance = if field == State.FieldName then 0 else (pos - start_pos).Magnitude
		if distance < bestd then
			best, bestd = field, distance
		end
	end
	return best
end

Manager.Add("guiding", function()
	if not next(Guiding) then
		Manager.EnabledTasks.guiding = nil
		return true
	end

	const field = find_field()
	if not field then
		return true
	end

	if field ~= State.FieldName then
		Field.Set(field, true, true)
	end

	const console = assert(State.Console)
	console.Status(true, `Farming {field} (Guiding Star)`)
	return "farm"
end)

const function refresh()
	Manager.Cancel("guiding", StateConfig.guiding and next(Guiding) ~= nil, State.Task1, "Cancelled", true)
end

--stars from before atlas was started
for _, star in workspace.Particles:GetChildren() do
	if star.Name == STAR_NAME and not Guiding[star] then
		Guiding[star] = {}
	end
end

refresh()
Config.OnChange("guiding", refresh)
Config.OnChange("guidingfieldsbl", refresh)
return nil
