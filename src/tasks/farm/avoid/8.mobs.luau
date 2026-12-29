const Manager = require("@s/core/manager")
const Config = require("@s/core/config")
const StateConfig = Config.State

const State = require("@s/state")
const Chasing = require("@s/features/chasing")
const Field = require("@s/movement/field")
const KeepAway = require("@s/features/keep_away")

--hits land at 10 to 14 studs
const RADIUS = 18

--the listener turns it on when a mob comes after us
Manager.Add("avoidmobs", function(context)
	const mobs = if StateConfig.avoid_mobs then Chasing() else nil
	if not mobs then
		Manager.EnabledTasks.avoidmobs = nil
		return true
	end

	const avoid = context.Avoid or {}
	context.Avoid = avoid
	const passing = context.AvoidMobs or {}
	context.AvoidMobs = passing

	const roots: { BasePart } = {}
	for root, range in mobs do
		avoid[root] = RADIUS
		passing[root] = range
		table.insert(roots, root)
	end

	--KeepAway only knows the current field
	if Field.Find(State.Root.Position) ~= State.FieldName then
		return true
	end
	return KeepAway(roots, RADIUS)
end, true, { "IgnoreField", "IgnoreAvoidMobs" })

Config.OnChange("avoid_mobs", function(value)
	if not value then
		Manager.EnabledTasks.avoidmobs = nil
	end
end)

return nil
