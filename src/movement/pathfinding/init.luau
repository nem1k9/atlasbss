const Types = require("@s/types")
const State = require("@s/state")
const StateConfig = require("@s/core/config").State

const Search = require("@s/movement/pathfinding/search")
const Blocked = require("@s/movement/pathfinding/route_rules")
const RunCustomPath = require("@s/movement/pathfinding/paths")
const Access = require("@s/movement/pathfinding/access")
const JumpCheck = require("@s/movement/pathfinding/jump_check")
const GetGliderRoute = require("@s/movement/pathfinding/glide").GetRoute

const FindNodesModule = require("@s/movement/pathfinding/find_nodes")
const FindNodes = FindNodesModule.Find
const HasObstacle = FindNodesModule.HasObstacle

const Walk = require("@s/movement/walk")
const DistanceSq = Walk.HorizontalDistanceSquared
const Stopped = Walk.Stopped
const InAir = Walk.InAir
const Jump = Walk.Jump
const WalkRoute = Walk.WalkRoute

const Services = require("@s/services")
const WaitWhile = Services.WaitWhile
const Player = Services.LocalPlayer

export type Waypoint = {
	read Position: Vector3,
	read Label: string,
	read Id: number?,
}

export type Path = { Waypoint }
export type Connections = { [number]: { [number]: string? } }
export type Waypoints = { Vector3 }

const Waypoints: Waypoints = require("@s/movement/pathfinding/mesh_data/waypoints")
const Connections = require("@s/movement/pathfinding/mesh_data/connections") :: Connections
const EdgeRules = require("@s/movement/pathfinding/mesh_data/edge_rules") :: Types.EdgeRules
const NodeRules = require("@s/movement/pathfinding/mesh_data/node_rules") :: Types.NodeRules
const CannonLinks = require("@s/movement/pathfinding/mesh_data/cannonlinks") :: Connections
const JumpLinks = require("@s/movement/pathfinding/mesh_data/jumplinks") :: Connections

local cannon_enabled = false
local jump_enabled = false

--jump speed that wasn't enough, by the waypoints of the shortcut
const failed_jumps: { [string]: number? } = {}

const function apply_links(links: Connections, enabled: boolean)
	for from, edges in links do
		const neighbors = Connections[from]

		for to, label in edges do
			neighbors[to] = if enabled then label else nil
		end
	end
end

--- Only the portals and cannons that the account has unlocked
const function apply_cannon_links()
	for from, edges in CannonLinks do
		const neighbors = Connections[from]
		for to, label in edges do
			neighbors[to] = if label and Access.CanUseLink(label) then label else nil
		end
	end
end

const function get_jumper()
	const humanoid = State.Humanoid
	const gravity = workspace.Gravity
	return {
		JumpSpeed = if humanoid.UseJumpPower then humanoid.JumpPower else math.sqrt(2 * gravity * humanoid.JumpHeight),
		WalkSpeed = humanoid.WalkSpeed,
		Gravity = gravity,
	}
end

const function can_use_jump(from: number, to: number): boolean
	const jumper = get_jumper()
	const failed = failed_jumps[`{from} {to}`]
	return (not failed or jumper.JumpSpeed > failed + 1)
		and JumpCheck.CanJump(jumper, Waypoints[from], Waypoints[to])
end

--- Jump power changes with boots, masks and buffs, so this is done for every path
const function apply_jump_links()
	for from, edges in JumpLinks do
		for to, label in edges do
			Connections[from][to] = if can_use_jump(from, to) then label else nil
		end
	end
end

--- The jump shortcut that goes from here to the target
const function find_jump_link(pos: Vector3, target: Vector3): (number?, number?)
	for from, edges in JumpLinks do
		if DistanceSq(pos, Waypoints[from]) > 36 or math.abs(pos.Y - Waypoints[from].Y) > 6 then
			continue
		end
		for to in edges do
			if Waypoints[to] == target then
				return from, to
			end
		end
	end
	return nil, nil
end

const function GetPath(
	start: Vector3,
	destination: Vector3,
	cannon: boolean?,
	jump_shortcuts: boolean?,
	custom_waypoints: Waypoints?,
	custom_connections: Connections?,
	ignore_gates: boolean?
): Path?
	if not custom_connections then
		const use_cannon = cannon == true
		if use_cannon then
			apply_cannon_links()
		elseif cannon_enabled then
			apply_links(CannonLinks, false)
		end
		cannon_enabled = use_cannon

		const use_jump = jump_shortcuts == true
		if use_jump then
			apply_jump_links()
		elseif jump_enabled then
			apply_links(JumpLinks, false)
		end
		jump_enabled = use_jump
	end

	const waypoints = custom_waypoints or Waypoints
	const connections = custom_connections or Connections
	const blocked: Types.Blocked? = if not custom_connections
		then Blocked(EdgeRules, NodeRules) or { Edges = {} }
		else nil
	if blocked and not ignore_gates then
		const edges = blocked.Edges or {}
		blocked.Edges = edges
		Access.BlockGates(edges, Waypoints, { Connections, JumpLinks })
	end

	-- stylua: ignore start
	const from, to = FindNodes(start, destination, waypoints, blocked and blocked.Nodes)
	if not from or not to then return nil end
	-- stylua: ignore end

	const cannon_links = if cannon and not custom_connections then CannonLinks else nil
	const start_blocked = if not custom_connections
		then function(first_pos: Vector3): boolean
			return HasObstacle(start, first_pos)
		end
		else nil

	return Search(waypoints, connections, from, to, start, destination, cannon_links, blocked, start_blocked)
end

const SIDE_ANGLES = { 90, -90, 135, -135, 180, 45, -45 }
const SIDE_SECONDS = 0.5
const SIDE_STEPS = 4
const MAX_DROP = 10
local stuck_pos: Vector3?
local stuck_times = 0

const ground_params = RaycastParams.new()
ground_params.RespectCanCollide = true

--- If there is ground all the way, a step on a platform could end in the air
const function has_ground(humanoid: Humanoid, root: BasePart, direction: Vector3): boolean
	ground_params.ExcludeInstances = { State.Character }
	ground_params.CollisionGroup = root.CollisionGroup

	const step = humanoid.WalkSpeed * SIDE_SECONDS / SIDE_STEPS
	for i = 1, SIDE_STEPS do
		if not workspace:Raycast(root.Position + direction * step * i, Vector3.new(0, -MAX_DROP, 0), ground_params) then
			return false
		end
	end
	return true
end

--- Thin walls can be missed when the path is made, then every new path goes into the same wall.
--- Walks to a side that is free so the next path starts somewhere else.
const function step_aside(humanoid: Humanoid, root: BasePart, target: Vector3)
	const start = root.Position
	const direction = Vector3.new(target.X - start.X, 0, target.Z - start.Z)
	if direction.Magnitude < 0.1 then
		return
	end

	for i = 1, #SIDE_ANGLES do
		--another side first every time, the first one could lead back to the same place
		const angle = SIDE_ANGLES[(i + stuck_times - 2) % #SIDE_ANGLES + 1]
		const side = CFrame.Angles(0, math.rad(angle), 0):VectorToWorldSpace(direction.Unit)
		if not has_ground(humanoid, root, side) then
			continue
		end
		if not Walk.MoveTowardFor(humanoid, root, start + side * 100, SIDE_SECONDS) then
			return
		elseif DistanceSq(start, root.Position) > 25 then
			return
		end
	end
end

--- Called when a path failed
const function check_stuck(humanoid: Humanoid, root: BasePart, target: Vector3)
	const pos = root.Position
	if not stuck_pos or (pos - stuck_pos).Magnitude > 3 then
		stuck_pos = pos
		stuck_times = 0
		return
	end

	stuck_times += 1
	step_aside(humanoid, root, target)
end

const function Pathfind(waypoint: Vector3, name: string?, waypoints: Path?): boolean
	const character = State.Character
	const humanoid = State.Humanoid
	const root = State.Root

	-- stylua: ignore start
	Walk.WaitUntilLanded(character, humanoid)
	if Stopped(humanoid) then return false end
	-- stylua: ignore end

	const walk_path = waypoints or GetPath(root.Position, waypoint, StateConfig.cannon, StateConfig.jump_shortcuts)
	if
		not walk_path
		and GetPath(root.Position, waypoint, StateConfig.cannon, StateConfig.jump_shortcuts, nil, nil, true)
	then
		--a reset wouldn't open the gate
		assert(State.Console).Warn(`Can't get to {name or "the target"} yet, it's behind a closed gate`)
		task.wait(1)
		return false
	end

	if not walk_path then
		const notify = assert(State.Notify)
		notify("No path found", name or "<no name>", { Type = "error" })

		if DistanceSq(root.Position, Player.SpawnPos.Value.Position) > 81 then
			humanoid.Health = 0
			Player.CharacterAdded:Wait()

			--dying cancels the current task but this task failed and not cancelled
			State.Context.Cancelled = nil
		end

		task.wait(1)
		return false
	end

	const draw_route = if _G.dev and StateConfig.dev_draw_paths
		then require("@s/movement/pathfinding/draw_route")
		else nil

	const path = if StateConfig.glider then GetGliderRoute(root.Position, walk_path) else walk_path
	const overlay = if draw_route then draw_route.Draw(root.Position, path) else nil
	local success = true
	local failed_target = waypoint

	for i, point in path do
		if Stopped(humanoid) then
			success = false
			break
		end

		const label = point.Label
		const should_jump = label == "Jump" or label == "Jump1"

		if label ~= "" and not should_jump then
			if RunCustomPath(label, point.Position) == false then
				success = false
				break
			end
		else
			const target = point.Position
			const start_y = root.Position.Y
			local link_from: number?, link_to: number?

			if should_jump then
				link_from, link_to = find_jump_link(root.Position, target)
				--a mask or buff could have changed since the path was made
				if link_from and link_to and not can_use_jump(link_from, link_to) then
					success = false
					failed_target = target
					break
				end

				if label == "Jump1" and humanoid.WalkSpeed > 55 then
					task.wait(0.1)
				end

				local distance: number

				WaitWhile(function()
					distance = DistanceSq(root.Position, target)
					return distance > 16 and not Stopped(humanoid) and InAir(character, humanoid)
				end, 4)

				if Stopped(humanoid) then
					success = false
					break
				end

				if distance > 16 or math.abs(start_y - target.Y) > 2 then
					Jump()
				end
			end

			const next_point = path[i + 1]
			if not WalkRoute(humanoid, root, target, next_point and next_point.Position, start_y) then
				success = false
				failed_target = target
				if link_from and link_to and not Stopped(humanoid) then
					failed_jumps[`{link_from} {link_to}`] = get_jumper().JumpSpeed
				end
				break
			end
		end
	end

	if not success and not Stopped(humanoid) then
		check_stuck(humanoid, root, failed_target)
	end
	humanoid:Move(Vector3.zero, false)

	if draw_route then
		draw_route.Clear(overlay)
	end
	return success
end

return {
	GetPath = GetPath,
	Pathfind = Pathfind,
}
