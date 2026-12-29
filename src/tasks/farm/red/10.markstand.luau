const Manager = require("@s/core/manager")
const State = require("@s/state")

const Config = require("@s/core/config")
const StateConfig = Config.State

const Items = require("@s/listeners/state").Items
const Marks = Items.Mark
const PreciseMarks = Items.PreciseMark

const FindField = require("@s/movement/field").Find
const GetBuffInfo = require("@s/remotes").GetBuffInfo
const MarksToggle = require("@s/listeners/functions/marks")

--keeps the edge of the player inside of the mark
const EDGE = 1
const MIN_RANGE = 10

--- Farms only inside of the nearest precise mark until the scorching star starts
Manager.Add("markstand", function(context)
	if not next(PreciseMarks) or GetBuffInfo("Scorching Star Aura") then
		return true
	end

	const start_pos = State.Root.Position
	local nearest: Vector3?
	local nearestd, radius = math.huge, 0

	for id in PreciseMarks do
		const mark = Marks[id]
		if not mark then
			continue
		end

		const pos = mark.Position
		mark.Field = mark.Field or FindField(pos)
		const dx = pos.X - start_pos.X
		const dz = pos.Z - start_pos.Z
		const distance = dx * dx + dz * dz

		if mark.Field == State.FieldName and distance < nearestd then
			nearest = pos
			nearestd = distance
			radius = mark.Radius
		end
	end

	if nearest then
		context.Origin = nearest
		context.Range = math.max(radius - EDGE, MIN_RANGE)
	end
	return true
end, true, { "Loot", "Avoid", "ComboField", "Origin", "IgnoreField" })

const function refresh()
	Manager.EnabledTasks.markstand = StateConfig.precise and StateConfig.precise_mark_stand or nil
	MarksToggle()
end

Config.OnChange("precise_mark_stand", refresh)
Config.Subscribe("precise", refresh)
refresh()
return nil
