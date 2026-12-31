const State = require("@s/state")
const WAIT_OFFSET = Vector3.new(0, 0, 2)

const PreRender = require("@s/services").RunService.PreRender
const Walk = require("@s/movement/walk")
const MoveTowardFor = Walk.MoveTowardFor
const WaitUntilLanded = Walk.WaitUntilLanded

const function DropWait(_target: Vector3): boolean
	task.wait(0.5)
	return WaitUntilLanded(State.Character, State.Humanoid)
end

const function TunnelBearDrop(target: Vector3): boolean
	task.wait(0.2)
	const humanoid, root = State.Humanoid, State.Root
	return MoveTowardFor(humanoid, root, target, 0.2) and MoveTowardFor(humanoid, root, target + WAIT_OFFSET, 0.2)
end

--the middle of the pipe on the Instant Converter, it's 8 studs wide
const HOLE_X, HOLE_Z = 284.3, -45.2
const HOLE_TOP = 86
const HOLE_SECONDS = 8

--- From the hill of the Yellow Cannon into the pipe that leads to the Tunnel Bear
const function TunnelBearHole(target: Vector3): boolean
	const humanoid, root = State.Humanoid, State.Root
	WaitUntilLanded(State.Character, humanoid)
	const end_time = os.clock() + HOLE_SECONDS

	while not Walk.Stopped(humanoid) and os.clock() < end_time do
		const pos = root.Position
		if pos.Y < target.Y + 6 then
			return true
		end

		const direction = Vector3.new(HOLE_X - pos.X, 0, HOLE_Z - pos.Z)
		const distance = direction.Magnitude
		if pos.Y < HOLE_TOP - 4 and distance > 7 then
			--fell next to it
			break
		end
		humanoid:Move(if distance > 0.6 then direction.Unit else Vector3.zero, false)
		PreRender:Wait()
	end
	return false
end

return {
	DropWait = DropWait,
	TunnelBearDrop = TunnelBearDrop,
	TunnelBearHole = TunnelBearHole,
}
