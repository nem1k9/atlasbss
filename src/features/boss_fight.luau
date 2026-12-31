const Types = require("@s/types")
const State = require("@s/state")
const Context = State.Context
const StateConfig = require("@s/core/config").State

const Services = require("@s/services")
const RunService = Services.RunService
const Player = Services.LocalPlayer

const Items = require("@s/listeners/state").Items
const FarmParticle = require("@s/movement").FarmParticle
const Materials = require("@s/features/materials").Run
const Core = require("@s/features/arena_core")

--the way out is chosen for where the boss will be in this many seconds
const LOOK_AHEAD = 0.6
const TOKEN_ROOM = 2
const TOKEN_SECONDS = 4
const MATERIALS_SECONDS = 1
const WAKE_SECONDS = 3
--running past the place where the boss comes down
const PASS_SECONDS = 15
--a token above or below this is on another floor
const FLOOR_HEIGHT = 12

export type Threat = { Root: BasePart, Keep: number }

export type Fight = {
	--- Walkable rectangle; the fight ends when the player is far outside of it.
	Center: Vector3,
	Size: Vector3,
	--- Everything to stay away from. The first one is the boss.
	Threats: () -> { Threat },
	--- How far from the boss the bees still attack it.
	Reach: number,
	Done: () -> boolean,
	MaxSeconds: number,
	--- Gives up when there is nothing to fight for this long.
	EmptySeconds: number,
	--- Name in the stinger and star saw lists.
	Material: string?,
	Oil: boolean?,
	--- Where to go when the boss does not come by itself.
	Wake: Vector3?,
	--- Walks around when there is nothing to pick up, for places where the pollen matters.
	Roam: boolean?,
	--- For a tunnel along X: where the boss comes down. The player runs to the long side of it right away.
	Tunnel: Vector3?,
}

export type FightResult = "done" | "cancelled" | "died" | "timeout" | "empty" | "outside"

const function Stopped(): boolean
	return Context.Cancelled == true or not State.Active or not StateConfig.autofarm
end

--- Monster of this player, or any with `anyone`. The name is without the level.
const function FindMonster(prefix: string, anyone: boolean?): Model?
	for _, model in workspace.Monsters:GetChildren() do
		if not model:IsA("Model") or string.sub(model.Name, 1, #prefix) ~= prefix then
			continue
		end

		const humanoid = model:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health <= 0 then
			continue
		end

		if anyone then
			return model
		end

		const target = model:FindFirstChild("Target")
		const value = if target and target:IsA("ObjectValue") then target.Value else nil
		if value and value.Name == Player.Name then
			return model
		end
	end
	return nil
end

const function IsAlive(model: Model): boolean
	const humanoid = model:FindFirstChildOfClass("Humanoid")
	return model:IsDescendantOf(workspace.Monsters) and (humanoid == nil or humanoid.Health > 0)
end

const function RootOf(model: Model?): BasePart?
	const root = if model then model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart else nil
	return if root and root:IsA("BasePart") then root else nil
end

const function UseMaterials(name: string?, oil: boolean?)
	const stingers = name ~= nil and StateConfig.stingers and (StateConfig.stingers_wl :: any)[name] == true
	const star_saw = name ~= nil and StateConfig.starsaw and (StateConfig.starsaw_wl :: any)[name] == true

	if stingers or star_saw or oil then
		Materials(nil, {
			Skip = true,
			Stingers = stingers,
			StarSaw = star_saw,
			Oil = oil,
		})
	end
end

const function to_area(center: Vector3, size: Vector3)
	return { X = center.X, Z = center.Z, HalfX = size.X / 2, HalfZ = size.Z / 2 }
end

--nearest token of the area with a free way to it
const function find_token(
	area: Core.ArenaArea,
	height: number,
	hazards: { Core.ArenaHazard },
	skip: { [number]: boolean? }
): (Vector3?, number?, Types.TokenBucket?)
	const me = State.Root.Position
	const speed = math.max(State.Humanoid.WalkSpeed, 1)
	const now = os.clock()
	local nearest: Vector3?, nearest_id: number?, nearest_bucket: Types.TokenBucket?
	local nearestd = math.huge

	for id, token in Items.TokensIdMap do
		const saved = (token.Bucket1 :: any)[id]
		if not saved or skip[id] then
			continue
		end

		const pos: Vector3 = if typeof(saved) == "Vector3" then saved else saved.Pos
		const distance = math.sqrt((pos.X - me.X) ^ 2 + (pos.Z - me.Z) ^ 2)

		if
			distance < nearestd
			and Core.Inside(pos, area)
			and math.abs(pos.Y - height) < FLOOR_HEIGHT
			and token.End - now > distance / speed
			and Core.Room(me, pos, hazards) >= TOKEN_ROOM
		then
			nearest, nearest_id, nearest_bucket, nearestd = pos, id, token.Bucket1, distance
		end
	end
	return nearest, nearest_id, nearest_bucket
end

const function random_point(area: Core.ArenaArea): { X: number, Z: number }
	return {
		X = area.X + (math.random() * 2 - 1) * area.HalfX * 0.9,
		Z = area.Z + (math.random() * 2 - 1) * area.HalfZ * 0.9,
	}
end

--- Fights inside the area: keeps away from the threats, picks up tokens and circles around the boss.
--- Waits for the respawn after a death.
const function Run(fight: Fight): FightResult
	const area = to_area(fight.Center, fight.Size)
	const start = os.clock()
	const skip: { [number]: boolean? } = {}

	local last_seen, last_inside, last_done = start, start, start
	local last_materials = 0
	local goal: { X: number, Z: number }?, escaping = nil, false
	local goal_until = 0
	local sense = 1
	local token_id: number?
	const tunnel = fight.Tunnel
	local passed = tunnel == nil

	while os.clock() - start < fight.MaxSeconds do
		const humanoid, root = State.Humanoid, State.Root
		const now = os.clock()

		if humanoid.Health <= 0 then
			Player.CharacterAdded:Wait()
			task.wait(1)
			return "died"
		elseif Stopped() then
			humanoid:Move(Vector3.zero, false)
			return "cancelled"
		end

		if now - last_done > 0.25 then
			last_done = now
			if fight.Done() then
				humanoid:Move(Vector3.zero, false)
				return "done"
			end
		end

		const me = root.Position
		if
			math.abs(me.X - area.X) < area.HalfX + 40
			and math.abs(me.Z - area.Z) < area.HalfZ + 40
			and math.abs(me.Y - fight.Center.Y) < 45
		then
			last_inside = now
		elseif now - last_inside > 2 then
			return "outside"
		end

		const threats = fight.Threats()
		const boss = if threats[1] then threats[1].Root.Position else nil
		const hazards: { Core.ArenaHazard } = {}

		for _, threat in threats do
			const pos = threat.Root.Position
			const ahead = pos + threat.Root.AssemblyLinearVelocity * LOOK_AHEAD
			table.insert(hazards, { X = pos.X, Z = pos.Z, R = threat.Keep })
			if (ahead - pos).Magnitude > 2 then
				table.insert(hazards, { X = ahead.X, Z = ahead.Z, R = threat.Keep })
			end
		end
		for point, radius in Items.Avoid do
			const pos = if typeof(point) == "Vector3" then point else point.Position
			if math.abs(pos.Y - me.Y) < 20 then
				table.insert(hazards, { X = pos.X, Z = pos.Z, R = radius or 0 })
			end
		end

		if boss then
			last_seen = now
			if now - last_materials > MATERIALS_SECONDS then
				last_materials = now
				UseMaterials(fight.Material, fight.Oil)
			end
		elseif now - last_seen > fight.EmptySeconds then
			humanoid:Move(Vector3.zero, false)
			return "empty"
		end

		const boss_distance = if boss then math.sqrt((boss.X - me.X) ^ 2 + (boss.Z - me.Z) ^ 2) else 0
		const danger = Core.Room(me, me, hazards) < 0

		if goal and (now > goal_until or not Core.Good(me, goal, hazards)) then
			if token_id then
				--reached or not reachable
				skip[token_id] = true
			end
			goal, escaping, token_id = nil, false, nil
		end

		local pass: { X: number, Z: number }?
		if tunnel then
			const keep = if threats[1] then threats[1].Keep else fight.Reach
			pass = Core.Pass(me, boss or tunnel, area, keep, not passed)
			if not pass or now - start > PASS_SECONDS then
				passed = true
			end
			if not boss and passed then
				pass = nil
			end
		end

		if pass then
			goal, escaping, token_id = pass, false, nil
			goal_until = 0
		elseif danger and not escaping then
			goal = Core.Escape(me, hazards, area, boss, fight.Reach)
			goal_until = now + 2
			escaping, token_id = true, nil
		elseif not goal then
			if boss and boss_distance > fight.Reach then
				const part = (boss_distance - fight.Reach + 3) / boss_distance
				const near = Core.Clamp({ X = me.X + (boss.X - me.X) * part, Z = me.Z + (boss.Z - me.Z) * part }, area)
				if Core.Good(me, near, hazards) then
					goal = near
					goal_until = now + 0.3
				end
			end

			if not goal then
				const pos, id = find_token(area, me.Y, hazards, skip)
				if pos and id then
					goal = pos
					goal_until = now + TOKEN_SECONDS
					token_id = id
				end
			end

			if not goal and boss and not fight.Roam then
				const distance = math.min(boss_distance, fight.Reach - 2)
				for _ = 1, 2 do
					const point = Core.Circle(me, boss, distance, sense, area)
					if point and Core.Good(me, point, hazards) then
						goal = point
						goal_until = now + 0.3
						break
					end
					sense = -sense
				end
			end

			const wake = fight.Wake
			if not goal and wake and not boss and now - last_seen > WAKE_SECONDS then
				if Core.Room(wake, wake, { { X = me.X, Z = me.Z, R = 3 } }) > 0 then
					goal = wake
					goal_until = now + 0.5
				end
			end

			if not goal and fight.Roam then
				const point = random_point(area)
				if Core.Good(me, point, hazards) then
					goal = point
					goal_until = now + 1.5
				end
			end
		elseif token_id and not Items.TokensIdMap[token_id] then
			goal, token_id = nil, nil
		end

		if goal then
			const direction = Vector3.new(goal.X - me.X, 0, goal.Z - me.Z)
			humanoid:Move(if direction.Magnitude > 0.5 then direction.Unit else Vector3.zero, false)
		else
			humanoid:Move(Vector3.zero, false)
		end
		RunService.PreRender:Wait()
	end

	State.Humanoid:Move(Vector3.zero, false)
	return "timeout"
end

--- Picks up everything in the area until nothing is left for `quiet` seconds; false when cancelled or dead.
const function Collect(center: Vector3, size: Vector3, max_seconds: number, quiet: number): boolean
	const area = to_area(center, size)
	const skip: { [number]: boolean? } = {}
	const start = os.clock()
	local last_seen = start

	while os.clock() - start < max_seconds do
		if State.Humanoid.Health <= 0 then
			Player.CharacterAdded:Wait()
			task.wait(1)
			return false
		elseif Stopped() then
			return false
		end

		const pos, id, bucket = find_token(area, State.Root.Position.Y, {}, skip)
		if pos and id then
			last_seen = os.clock()
			--only for the farm tasks, a leftover one would stop every walk here
			Context.Cancelled2 = nil
			FarmParticle(pos, 4, bucket, id, true)
			if not Context.Cancelled2 then
				skip[id] = true
			end
		elseif os.clock() - last_seen > quiet then
			break
		end
		RunService.Heartbeat:Wait()
	end
	return not Stopped()
end

return {
	Run = Run,
	Collect = Collect,
	FindMonster = FindMonster,
	RootOf = RootOf,
	IsAlive = IsAlive,
	Stopped = Stopped,
	UseMaterials = UseMaterials,
}
