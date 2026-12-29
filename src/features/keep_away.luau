const State = require("@s/state")
const Context = State.Context
const RunService = require("@s/services").RunService
const Core = require("@s/features/keep_away_core")

const MAX_SECONDS = 3
--a bit more than the radius, so it does not start again right away
const EXTRA = 3
--the way out is chosen for where a mob will be in this many seconds
const LOOK_AHEAD = 0.7

--walks away from mobs until every one is `radius` away; false when it had to move
return function(mobs: { BasePart }, radius: number): boolean
	const field_pos, field_size = State.FieldPosition, State.FieldSize
	const root = State.Root
	if not field_pos or not field_size then
		return true
	end

	const function points(ahead: number): { Core.Point }
		const list = {}
		for _, mob in mobs do
			if mob.Parent then
				table.insert(list, mob.Position + mob.AssemblyLinearVelocity * ahead)
			end
		end
		return list
	end

	const start = os.clock()
	local moved = false
	local goal: Core.Point?
	local keep = radius

	while os.clock() - start < MAX_SECONDS and State.Humanoid.Health > 0 and not Context.Cancelled do
		const me = root.Position
		if Core.Nearest(me, me, points(0)) >= keep then
			break
		end
		keep = radius + EXTRA

		--changing the goal every frame would keep a slow character on the spot
		const seen = points(LOOK_AHEAD)
		local target = goal
		if not target or not Core.Good(me, target, seen, radius) then
			target = Core.Escape(me, seen, field_pos, field_size, radius + EXTRA)
			goal = target
		end

		const direction = Vector3.new(target.X - me.X, 0, target.Z - me.Z)
		if direction.Magnitude < 2 then
			break
		end
		moved = true
		State.Humanoid:Move(direction.Unit, false)
		RunService.PreRender:Wait()
	end
	return not moved
end
