const State = require("@s/state")
const PreRender = require("@s/services").RunService.PreRender

const Walk = require("@s/movement/walk")
const DistanceSq = Walk.HorizontalDistanceSquared
const Stopped = Walk.Stopped
const InAir = Walk.InAir

const BRAKE_SECONDS = 0.8
const JUMP_SECONDS = 4
--slows down this close to the target, so that it lands on the middle and doesn't slide off
const SLOW_SECONDS = 0.1
--lower than both ends of the jump is a fall
const FALL_HEIGHT = 5
--jumps that are further start from the edge while running
const FAR_JUMP = 16
const RUN_SECONDS = 0.5
const EDGE_RANGE = 2.5

const params = RaycastParams.new()
params.RespectCanCollide = true

--- The platforms to the moon only exist at night, they can be walked through at day
const function IsOpen(): boolean
	const platforms = workspace:FindFirstChild("Platforms")
	const folder = if platforms then platforms:FindFirstChild("NightPlatforms") else nil
	if not folder then
		return true
	end

	for _, part in folder:GetChildren() do
		--these need a mask and aren't on the way
		if part:IsA("BasePart") and not part.CanCollide and not part:FindFirstChild("OwnToReveal") then
			return false
		end
	end
	return true
end

const function brake(humanoid: Humanoid, root: BasePart, character: Model)
	const end_time = os.clock() + BRAKE_SECONDS

	while not Stopped(humanoid) and os.clock() < end_time do
		humanoid:Move(Vector3.zero, false)
		PreRender:Wait()

		const velocity = root.AssemblyLinearVelocity
		if velocity.X * velocity.X + velocity.Z * velocity.Z < 1 and not InAir(character, humanoid) then
			return
		end
	end
end

const function run_to_edge(humanoid: Humanoid, root: BasePart, character: Model, target: Vector3)
	const end_time = os.clock() + RUN_SECONDS
	params.ExcludeInstances = { character }
	params.CollisionGroup = root.CollisionGroup

	while not Stopped(humanoid) and os.clock() < end_time do
		const pos = root.Position
		const direction = Vector3.new(target.X - pos.X, 0, target.Z - pos.Z).Unit
		--faster ones are over the edge sooner
		const range = EDGE_RANGE + humanoid.WalkSpeed / 30
		if not workspace:Raycast(pos + direction * range, Vector3.new(0, -8, 0), params) then
			return
		end

		humanoid:Move(direction, false)
		PreRender:Wait()
	end
end

--- Jumps to the next platform, false when it was missed
const function Night(target: Vector3): boolean
	const character, humanoid, root = State.Character, State.Humanoid, State.Root

	--the walk to the edge would go on into the jump
	brake(humanoid, root, character)
	if Stopped(humanoid) or not IsOpen() then
		return false
	end

	const start = root.Position
	const start_distance = math.sqrt(DistanceSq(start, target))
	if start_distance > FAR_JUMP then
		run_to_edge(humanoid, root, character, target)
	end

	const lowest = math.min(start.Y, target.Y) - FALL_HEIGHT

	const started = os.clock()
	local left_ground = false
	Walk.Jump()

	while os.clock() - started < JUMP_SECONDS do
		if Stopped(humanoid) then
			return false
		end

		const pos = root.Position
		if pos.Y < lowest then
			break
		end

		const in_air = InAir(character, humanoid) or humanoid:GetState() == Enum.HumanoidStateType.Jumping
		left_ground = left_ground or in_air
		if left_ground and not in_air then
			break
		end

		const offset = Vector3.new(target.X - pos.X, 0, target.Z - pos.Z)
		const distance = offset.Magnitude
		const slow_range = humanoid.WalkSpeed * SLOW_SECONDS
		humanoid:Move(if distance > 0.5 then offset.Unit * math.min(distance / slow_range, 1) else Vector3.zero, false)
		PreRender:Wait()
	end

	brake(humanoid, root, character)
	const pos = root.Position
	if Stopped(humanoid) or pos.Y < lowest then
		return false
	end

	--the side of the honey pot is far from its point, but it's higher than the platform. The next step walks up
	return math.sqrt(DistanceSq(pos, target)) < 6 or target.Y > start.Y and pos.Y > start.Y + 2
end

return {
	IsOpen = IsOpen,
	Night = Night,
}
