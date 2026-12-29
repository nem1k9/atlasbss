const State = require("@s/state")
const Remotes = require("@s/remotes")
const Toys = require("@s/features/toys")
const Movement = require("@s/movement")
const GetPath = require("@s/movement/pathfinding").GetPath
const StateConfig = require("@s/core/config").State
const Player = require("@s/services").LocalPlayer

const function Get(name: string): (Instance?, BasePart?)
	const toy = workspace.Toys:FindFirstChild(name)
	const platform = if toy then toy:FindFirstChild("Platform") else nil
	return toy, if platform and platform:IsA("BasePart") then platform else nil
end

--- Seconds until the toy can be used; the game's own text decides about requirements and items.
const function Cooldown(name: string): number
	const toy, platform = Get(name)
	if not toy or not platform then
		return math.huge
	end

	const busy = toy:FindFirstChild("Busy")
	if busy and busy:IsA("BoolValue") and busy.Value then
		return 30
	end
	return Toys.GetCooldown(name, toy, Remotes.Cache())
end

--- Walks to the toy and presses it once; false when it could not be reached or used.
const function Use(name: string): boolean
	const _, platform = Get(name)
	if not platform then
		return false
	end

	const pos = platform.Position
	--walking without a path would reset the character
	if
		(State.Root.Position - pos).Magnitude > 9
		and not GetPath(State.Root.Position, pos, StateConfig.cannon, StateConfig.jump_shortcuts)
	then
		return false
	end

	if not Movement.Move(pos, name) or Cooldown(name) > 0 then
		return false
	end

	const toy = Get(name)
	if not toy then
		return false
	end
	Remotes.Button("Toys", false, Player, toy)
	return true
end

return {
	Get = Get,
	Cooldown = Cooldown,
	Use = Use,
}
