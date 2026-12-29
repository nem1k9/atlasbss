const State = require("@s/state")
const StateConfig = require("@s/core/config").State
const Field = require("@s/movement/field")
const FieldAvailable = require("@s/features/field_available")

--in case the value from the server gets stuck
const MAX_SECONDS = 900
local started: number?

--- The beacon is busy while Gummy Bear covers the fields with gumdrops and goo
const function is_running(beacon: Instance?): boolean
	const busy = if beacon then beacon:FindFirstChild("Busy") else nil
	if not busy or not busy:IsA("BoolValue") or not busy.Value then
		started = nil
		return false
	end

	const start = started or os.clock()
	started = start
	return os.clock() - start < MAX_SECONDS
end

--- The field to farm during a Gummy Siege, or nil. The client isn't told which fields get goo, so this is
--- the selected field if it's allowed, then the one being farmed, then the closest allowed one to the beacon
return function(): string?
	const beacon = workspace.Toys:FindFirstChild("Gummy Beacon")
	if not is_running(beacon) then
		return nil
	end

	const blocked = StateConfig.gummy_beacon_fields_bl
	for _, field in { StateConfig.field, State.FarmingFieldName or StateConfig.field } do
		if not blocked[field] and FieldAvailable(field) then
			return field
		end
	end

	const platform = if beacon then beacon:FindFirstChild("Platform") else nil
	const pos = if platform and platform:IsA("BasePart") then platform.Position else State.Root.Position

	local best: string?
	local best_distance = math.huge
	for field in Field.FieldNames do
		const zone = workspace.FlowerZones:FindFirstChild(field)
		if not blocked[field] and zone and zone:IsA("BasePart") and FieldAvailable(field) then
			const distance = (zone.Position - pos).Magnitude
			if distance < best_distance then
				best, best_distance = field, distance
			end
		end
	end
	return best
end
