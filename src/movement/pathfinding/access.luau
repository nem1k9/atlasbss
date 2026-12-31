-- What the account can't use yet: closed gates, portals and cannons.

const Remotes = require("@s/remotes")

type Connections = { [number]: { [number]: string? } }
type Edges = { [number]: { [number]: boolean? } }

const CHECK_SECONDS = 1
--nodes further away than this from a door don't have a connection through it
const NODE_RANGE = 45
const DOOR_MARGIN = 0.5

--every other label of the cannon links is a landing spot of the Red Cannon
const LINK_TOYS: { [string]: string } = {
	BluePortal = "Blue Portal",
	RedPortal = "Red Portal",
	BlueCannon = "Blue Cannon",
	YellowCannon = "Yellow Cannon",
	Slingshot = "Slingshot",
}

const checked: { [string]: { Time: number, Open: boolean }? } = {}

const function is_toy_open(name: string): boolean
	const last = checked[name]
	if last and os.clock() - last.Time < CHECK_SECONDS then
		return last.Open
	end

	const toy = workspace.Toys:FindFirstChild(name)
	const module = if toy then toy:FindFirstChild("Requirements") else nil
	local open = toy ~= nil

	if module and module:IsA("ModuleScript") then
		const ok, met = pcall(function()
			return Remotes.StatTools.CheckReqs(Remotes.Cache(), (require :: any)(module))
		end)
		open = ok and met == true
	end

	checked[name] = { Time = os.clock(), Open = open }
	return open
end

--- If the portal or cannon behind a link can be used
const function CanUseLink(label: string): boolean
	return is_toy_open(LINK_TOYS[label] or "Red Cannon")
end

--- If the straight way between the points goes through the part
const function crosses(part: BasePart, from: Vector3, to: Vector3): boolean
	const a = part.CFrame:PointToObjectSpace(from)
	const b = part.CFrame:PointToObjectSpace(to)
	const half = part.Size / 2
	local enter, leave = 0, 1

	for _, axis in { "X", "Y", "Z" } do
		const start = (a :: any)[axis]
		const way = (b :: any)[axis] - start
		const limit = (half :: any)[axis] + DOOR_MARGIN

		if math.abs(way) < 0.001 then
			if math.abs(start) > limit then
				return false
			end
			continue
		end

		const t1, t2 = (-limit - start) / way, (limit - start) / way
		enter = math.max(enter, math.min(t1, t2))
		leave = math.min(leave, math.max(t1, t2))
		if enter > leave then
			return false
		end
	end
	return true
end

const door_edges: { [BasePart]: { { From: number, To: number } }? } = {}

const function get_door_edges(door: BasePart, points: { Vector3 }, all: { Connections }): { { From: number, To: number } }
	const known = door_edges[door]
	if known then
		return known
	end

	const range = NODE_RANGE + door.Size.Magnitude / 2
	const edges = {}

	for from, position in points do
		if (position - door.Position).Magnitude > range then
			continue
		end
		for _, connections in all do
			for to, label in connections[from] or {} do
				--portals, drops and flights have their own way
				const walked = label == "" or string.find(label :: string, "Jump", 1, true) ~= nil
				if walked and points[to] and crosses(door, position, points[to]) then
					table.insert(edges, { From = from, To = to })
				end
			end
		end
	end

	door_edges[door] = edges
	return edges
end

--- Adds every connection that goes through a closed gate. The game keeps the doors of closed gates solid.
const function BlockGates(blocked: Edges, points: { Vector3 }, all: { Connections })
	const gates = workspace:FindFirstChild("Gates")
	if not gates then
		return
	end

	for _, gate in gates:GetChildren() do
		const door = gate:FindFirstChild("Door")
		if not door or not door:IsA("BasePart") or not door.CanCollide then
			continue
		end
		for _, edge in get_door_edges(door, points, all) do
			const row = blocked[edge.From] or {}
			blocked[edge.From] = row
			row[edge.To] = true
		end
	end
end

return {
	CanUseLink = CanUseLink,
	BlockGates = BlockGates,
}
