const State = require("@s/state")
const WAIT_OFFSET = Vector3.new(0, 0, 2)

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

return {
	DropWait = DropWait,
	TunnelBearDrop = TunnelBearDrop,
}
