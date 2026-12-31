--!strict
-- Which jump shortcuts can be made, with no Roblox access.

type Jumper = { read JumpSpeed: number, read WalkSpeed: number, read Gravity: number }

--feet have to get a bit over the edge
const MARGIN = 0.25
--waypoints aren't at the edge of the ground they are on
const EDGE = 13

const function JumpHeight(jumper: Jumper): number
	return jumper.JumpSpeed * jumper.JumpSpeed / (2 * jumper.Gravity)
end

const function CanJump(jumper: Jumper, from: Vector3, to: Vector3): boolean
	const rise = to.Y - from.Y + MARGIN
	const speed = jumper.JumpSpeed
	const left = speed * speed - 2 * jumper.Gravity * rise
	if left < 0 then
		return false
	end

	--until it's back down at the height of the target
	const seconds = (speed + math.sqrt(left)) / jumper.Gravity
	const x, z = to.X - from.X, to.Z - from.Z
	return math.sqrt(x * x + z * z) <= jumper.WalkSpeed * seconds + EDGE
end

return {
	JumpHeight = JumpHeight,
	CanJump = CanJump,
}
