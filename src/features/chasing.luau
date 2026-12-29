const State = require("@s/state")
const Player = require("@s/services").LocalPlayer
const Items = require("@s/listeners/state").Items

const PASS_RANGE = 15
const MOB_RANGE = 90

--mobs near the player that are after them, with the distance a walk keeps from them
return function(): { [BasePart]: number }?
	const pos = State.Root.Position
	local avoid: { [BasePart]: number }?
	for mob in Items.Mob do
		const target = mob:FindFirstChild("Target")
		const root = mob:FindFirstChild("HumanoidRootPart")
		const humanoid = mob:FindFirstChildOfClass("Humanoid")
		if
			target
			and target:IsA("ObjectValue")
			and root
			and root:IsA("BasePart")
			and target.Value
			and target.Value.Name == Player.Name
			--a dead mob stays for a moment
			and not (humanoid and humanoid.Health <= 0)
			and (root.Position - pos).Magnitude < MOB_RANGE
		then
			const list = avoid or {}
			avoid = list
			list[root] = PASS_RANGE
		end
	end
	return avoid
end
