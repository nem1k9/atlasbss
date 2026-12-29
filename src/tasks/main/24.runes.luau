const Types = require("@s/types")
const Manager = require("@s/core/manager")
const QuestNote = require("@s/features/quest_note")
const Config = require("@s/core/config")
const StateConfig = Config.State

const State = require("@s/state")
const Context = State.Context

const Services = require("@s/services")
const RunService = Services.RunService
const Player = Services.LocalPlayer
const WaitWhile = Services.WaitWhile

const Remotes = require("@s/remotes")
const Items = require("@s/listeners/state").Items
const Field = require("@s/movement/field")
const Walk = require("@s/movement/walk")
const Farm = require("@s/tasks").Farm
const Loot = require("@s/features/loot")
const Happenings = require("@s/features/happenings")
const Core = require("@s/features/happenings_core")

const CHECK_SECONDS = 1
const MAX_DEATHS = 3
const LOOT_SECONDS = 12
const LOOT_QUIET_SECONDS = 2

--the button shows up 14 studs from the rune
const PRESS_RANGE = 10
--the hive piece flies to the rune and then to the field
const START_SECONDS = 25
const RETRY_SECONDS = 180
--an anomaly without an end time (it started before Atlas) can't keep us forever
const MAX_SECONDS = 900
--walking there and converting on the way
const TRAVEL_SECONDS = 150

--flowers have to be collected close to a bramble or shoot, but not in its vines
const WORK_RADIUS = 11
const BRAMBLE_BODY = 4
const THORN_RADIUS = 12
const WAVE_RADIUS = 7
const WAVE_SECONDS = 1.2
const WANDER_SECONDS = 1.5
const LOOK_AHEAD = 0.25

const CLIMB_TRIES = 3
const CLIMB_SECONDS = 7
--a normal jump gets this high, a jump from a shoot goes 40 studs up
const MAX_STEP = 16

type Point = { X: number, Z: number }
type Work = {
	Center: Vector3,
	--- How far from the center flowers and tokens are taken
	Radius: number,
	Hazards: { { X: number, Z: number, Radius: number } },
}

local next_check = 0
const deaths: { [Instance]: number? } = setmetatable({}, { __mode = "k" }) :: any
const climbs: { [Instance]: number? } = setmetatable({}, { __mode = "k" }) :: any
const paths: { [Instance]: { Text: string, Path: any } } = setmetatable({}, { __mode = "k" }) :: any

const function stopped(): boolean
	return Context.Cancelled == true or not State.Active or not StateConfig.autofarm
end

--true if the player died, returns after the respawn
const function died(folder: Instance?): boolean
	if State.Humanoid.Health > 0 then
		return false
	end

	if folder then
		const times = (deaths[folder] or 0) + 1
		deaths[folder] = times

		if times >= MAX_DEATHS then
			Happenings.Ignored[folder] = true
			const console = assert(State.Console)
			console.Warn("Died to the anomaly too many times, ignoring it")
		end
	end

	Player.CharacterAdded:Wait()
	task.wait(1)
	return true
end

const function number(instance: Instance, name: string): number?
	const value = instance:GetAttribute(name)
	return if type(value) == "number" then value else nil
end

const function vector(instance: Instance, name: string): Vector3?
	const value = instance:GetAttribute(name)
	return if typeof(value) == "Vector3" then value else nil
end

const function level_name(data: Types.AnomalyData): string
	const folder = data.Folder
	if data.Kind == "Bamboo Shoots" then
		return "Bamboo Shoots"
	elseif data.Kind == "Bramble" then
		return `Rosebud (Lvl {number(folder, "RosebudLevel") or 1})`
	end
	return `Sunflower Beams (Lvl {number(folder, "Level") or 1})`
end

--- Sunflower Beams: stay in the good light, the other ones burn
const function light_spot(node: Instance, now: number): Vector3?
	const pos = vector(node, "Pos")
	if not pos then
		return nil
	end

	const text = node:GetAttribute("RagePath")
	local path
	if type(text) == "string" and text ~= "" then
		const saved = paths[node]
		if saved and saved.Text == text then
			path = saved.Path
		else
			path = Core.ReadPath(text)
			paths[node] = { Text = text, Path = path }
		end
	end

	const spot = Core.LightSpot(pos, vector(node, "Vel"), number(node, "At"), path, now, LOOK_AHEAD)
	return Vector3.new(spot.X, pos.Y, spot.Z)
end

const function beams_work(folder: Instance): Work?
	const good = number(folder, "Good") or 1
	const now = workspace:GetServerTimeNow()
	local work: Work?
	const hazards = {}

	for _, node in folder:GetChildren() do
		const index = tonumber(string.match(node.Name, "^Beam(%d+)$"))
		const spot = if index then light_spot(node, now) else nil
		if not spot then
			continue
		end

		const radius = number(node, "Radius") or 12
		if index == good then
			work = { Center = spot, Radius = radius * 0.7, Hazards = hazards }
		elseif node:GetAttribute("On") == true and node:GetAttribute("Dark") ~= true then
			table.insert(hazards, { X = spot.X, Z = spot.Z, Radius = radius })
		end
	end
	return work
end

--- Fills the meter of one bramble after another and dodges what they throw
const function bramble_work(folder: Instance, current: Instance?): (Work?, Instance?)
	const pos = State.Root.Position
	const now = workspace:GetServerTimeNow()
	const hazards = {}
	local best: Instance?
	local best_pos: Vector3?
	local best_score = -math.huge

	for _, bramble in folder:GetChildren() do
		if not bramble:IsA("Model") or bramble:GetAttribute("State") ~= "Up" then
			continue
		end

		const top = bramble:FindFirstChild("Top")
		const spot = if top and top:IsA("BasePart") then top.Position else bramble:GetPivot().Position
		table.insert(hazards, { X = spot.X, Z = spot.Z, Radius = BRAMBLE_BODY })

		const id = number(bramble, "BrambleID")
		const thorns = if id then Items.BrambleThorns[id] else nil
		if thorns and thorns > now then
			table.insert(hazards, { X = spot.X, Z = spot.Z, Radius = THORN_RADIUS })
		end

		--the one that is almost done first, tenacious ones heal when nobody is there
		const need = number(bramble, "Need") or 1
		const done = (number(bramble, "Meter") or 0) / math.max(need, 1)
		local score = done * 40 - Core.Distance(pos, spot)
		if bramble == current then
			score += 25
		end
		if bramble:GetAttribute("Tenacious") == true and Happenings.Wanted.Tenacious then
			score += 1000
		end

		if score > best_score then
			best, best_pos, best_score = bramble, spot, score
		end
	end

	for _, wave in Items.BrambleWave do
		for _, hazard in Core.WaveHazards(wave :: any, now, WAVE_SECONDS, WAVE_RADIUS) do
			table.insert(hazards, hazard)
		end
	end

	if best and best_pos then
		return { Center = best_pos, Radius = WORK_RADIUS, Hazards = hazards }, best
	end

	--between two rounds of brambles
	const center = State.FieldPosition
	return if center then { Center = center, Radius = 25, Hazards = hazards } else nil, nil
end

const function shoot_platform(shoot: Instance): BasePart?
	const platform = shoot:FindFirstChild("Platform")
	return if platform and platform:IsA("BasePart") then platform else nil
end

--- Collects flowers around the shoots that aren't grown yet
const function bamboo_work(folder: Instance, current: Instance?): (Work?, Instance?)
	const pos = State.Root.Position
	const hazards = {}
	local best: Instance?
	local best_pos: Vector3?
	local best_radius = WORK_RADIUS
	local best_score = -math.huge

	for _, shoot in folder:GetChildren() do
		const platform = shoot_platform(shoot)
		if not platform then
			continue
		end

		--not dangerous, but nobody can walk through one
		const body = platform.Size.Y / 2
		if shoot:GetAttribute("Solid") == true then
			table.insert(hazards, { X = platform.Position.X, Z = platform.Position.Z, Radius = body })
		end

		if shoot:GetAttribute("Locked") == true then
			continue
		end

		const need = number(shoot, "Need") or 1
		const done = (number(shoot, "Meter") or 0) / math.max(need, 1)
		local score = done * 40 - Core.Distance(pos, platform.Position)
		if shoot == current then
			score += 25
		end

		if score > best_score then
			best, best_pos, best_score = shoot, platform.Position, score
			best_radius = math.max(WORK_RADIUS, body + 7)
		end
	end

	if best and best_pos then
		return { Center = best_pos, Radius = best_radius, Hazards = hazards }, best
	end

	const center = State.FieldPosition
	return if center then { Center = center, Radius = 25, Hazards = hazards } else nil, nil
end

--- Jumps on a low shoot, which throws the player up, and then flies to the token at the top
const function climb(data: Types.AnomalyData)
	const token = data.TokenPos
	if not token then
		return
	end

	const root = State.Root
	const humanoid = State.Humanoid
	const ground = assert(State.FieldPosition).Y
	local base: BasePart?
	local based = math.huge

	for _, shoot in data.Folder:GetChildren() do
		const platform = shoot_platform(shoot)
		if platform and shoot:GetAttribute("Solid") == true then
			--the platform is a cylinder that lies on its side, X is its height
			const top = platform.Position.Y + platform.Size.X / 2
			const distance = Core.Distance(platform.Position, token)
			if top - ground < MAX_STEP and distance < based then
				base, based = platform, distance
			end
		end
	end

	if not base then
		return
	end

	const console = assert(State.Console)
	console.Status(nil, "Jumping to the token above the Bamboo Shoots")

	if not Walk.WalkTo(humanoid, root, base.Position, base.Size.Y / 2 + 4) then
		return
	end

	const top = base.Position.Y + base.Size.X / 2
	const start = os.clock()
	local launched = false
	humanoid.Jump = true

	while os.clock() - start < CLIMB_SECONDS and data.Status ~= "Claimed" do
		if stopped() or humanoid.Health <= 0 or not data.Folder.Parent then
			return
		end

		const pos = root.Position
		--faster than a normal jump means that the shoot threw us
		launched = launched or root.AssemblyLinearVelocity.Y > 100
		if not launched and pos.Y > top then
			--the shoot looks at this when we land on it
			humanoid.Jump = true
		end

		const goal = if launched then token else base.Position
		const dx, dz = goal.X - pos.X, goal.Z - pos.Z
		const distance = math.sqrt(dx * dx + dz * dz)
		const direction = if distance > 1 then Vector3.new(dx, 0, dz).Unit else Vector3.zero
		humanoid:Move(direction, false)
		RunService.PreRender:Wait()

		if launched and root.Position.Y < ground + 6 and root.AssemblyLinearVelocity.Y > -5 then
			break
		end
	end
	humanoid:Move(Vector3.zero, false)
end

const function nearest_token(work: Work, field: string): Vector3?
	const bucket = Items.Field[field]
	if not bucket then
		return nil
	end

	const pos = State.Root.Position
	local nearest: Vector3?
	local nearestd = math.huge

	const function check(token: Vector3?)
		if
			token
			and math.abs(token.Y - pos.Y) < 6
			and Core.Distance(token, work.Center) < work.Radius
			and Core.Danger(token, work.Hazards) <= 0
		then
			const distance = Core.Distance(token, pos)
			if distance < nearestd then
				nearest, nearestd = token, distance
			end
		end
	end

	for _, tokens in { bucket.Token, bucket.PriorityToken, bucket.PriorityTokenLoot, bucket.TokenLink } do
		for _, token in tokens do
			check(token)
		end
	end
	for _, token in bucket.BuffToken do
		if token then
			check(token.Pos)
		end
	end
	return nearest
end

const function random_spot(work: Work): Point
	local spot: Point = work.Center
	for _ = 1, 12 do
		const angle = math.random() * math.pi * 2
		const distance = math.sqrt(math.random()) * work.Radius
		spot = {
			X = work.Center.X + math.cos(angle) * distance,
			Z = work.Center.Z + math.sin(angle) * distance,
		}
		if Core.Danger(spot, work.Hazards) <= 0 then
			break
		end
	end
	return spot
end

const function bag_full(): boolean
	const stats = Player.CoreStats
	return stats.Pollen.Value >= stats.Capacity.Value
end

--- Works on an anomaly until it's over; false when cancelled or dead
const function fight(data: Types.AnomalyData): boolean
	const folder = data.Folder
	const field = data.Field
	const console = assert(State.Console)
	const start = os.clock()

	Field.Set(field)

	local target: Instance?
	local last: Point?
	--relative to the center, because lights move
	local offset: Point?
	local offset_until = 0
	local shown: string?
	local last_here = os.clock()

	while folder.Parent and Happenings.IsWanted(data.Kind) and os.clock() - start < MAX_SECONDS do
		if died(folder) or stopped() then
			return false
		end

		if Happenings.Ignored[folder] then
			return false
		end

		if Field.Find(State.Root.Position) ~= field or (StateConfig.convert_honey and bag_full()) then
			--walks to the field, converts first if the settings want that
			shown = nil
			console.Status(nil, "Going to the anomaly in", field)
			Farm({ IgnoreMats = true, IgnorePrio = true, IgnoreFlower = true, Loot = true })
			if died(folder) or stopped() then
				return false
			end
			RunService.Heartbeat:Wait()

			if Field.Find(State.Root.Position) ~= field then
				if os.clock() - last_here > TRAVEL_SECONDS then
					Happenings.Ignored[folder] = true
					console.Warn("Could not get to the anomaly in", field)
					return false
				end
				continue
			end
		end
		last_here = os.clock()

		const name = level_name(data)
		if shown ~= name then
			shown = name
			console.Status(nil, "Farming", name)
		end

		local work: Work?
		const previous = target
		if data.Kind == "Sunflower Beams" then
			work = beams_work(folder)
		elseif data.Kind == "Bramble" then
			work, target = bramble_work(folder, target)
		else
			work, target = bamboo_work(folder, target)

			const tries = climbs[folder] or 0
			if data.Status == "Unlocked" and tries < CLIMB_TRIES then
				climbs[folder] = tries + 1
				climb(data)
				continue
			end
		end

		if not work then
			State.Humanoid:Move(Vector3.zero, false)
			RunService.Heartbeat:Wait()
			continue
		end

		const pos = State.Root.Position
		local goal: Point? = nearest_token(work, field)
		if not goal then
			local spot = if offset and target == previous
				then { X = work.Center.X + offset.X, Z = work.Center.Z + offset.Z }
				else nil

			if
				not spot
				or os.clock() > offset_until
				or Core.Distance(pos, spot) < 2
				or Core.Danger(spot, work.Hazards) > 0
			then
				const new = random_spot(work)
				offset = { X = new.X - work.Center.X, Z = new.Z - work.Center.Z }
				offset_until = os.clock()
					+ WANDER_SECONDS
					+ Core.Distance(pos, new) / math.max(State.Humanoid.WalkSpeed, 1)
				spot = new
			end
			goal = spot
		end

		const direction = Core.Steer(pos, goal :: Point, work.Hazards, last)
		last = direction
		State.Humanoid:Move(if direction then Vector3.new(direction.X, 0, direction.Z) else Vector3.zero, false)
		RunService.PreRender:Wait()
	end

	State.Humanoid:Move(Vector3.zero, false)
	if os.clock() - start >= MAX_SECONDS then
		Happenings.Ignored[folder] = true
	end
	return not stopped()
end

--- Walks to a rune and activates it; false when it didn't work
const function press(rune: Types.Rune, field: string, change: boolean?): boolean
	const entry = rune.Entry
	const console = assert(State.Console)
	console.Status(nil, if change then "Changing the Rune in" else "Activating the Rune in", field)
	Happenings.RetryAt[entry.ID] = os.clock() + RETRY_SECONDS
	Field.Set(field)

	const start = os.clock()
	while Field.Find(State.Root.Position) ~= field do
		if os.clock() - start > 90 then
			return false
		end

		Farm({ IgnoreMats = true, IgnorePrio = true, IgnoreFlower = true, Loot = true })
		if died() or stopped() then
			return false
		end
		RunService.Heartbeat:Wait()
	end

	--runes are on a wall next to the field, so stop a bit before it
	const hole = entry.CFrame.Position
	const out = entry.CFrame.LookVector
	const field_pos = assert(State.FieldPosition)
	const flat = Vector3.new(field_pos.X - hole.X, 0, field_pos.Z - hole.Z).Unit
	const side = if out:Dot(flat) < 0 then -out else out
	const spot = hole + Vector3.new(side.X, 0, side.Z) * 5

	const function away(): number
		return Core.Distance(State.Root.Position, hole)
	end

	Walk.WalkTo(State.Humanoid, State.Root, spot, 3)
	if away() > PRESS_RANGE and not stopped() then
		require("@s/movement/pathfinding").Pathfind(spot, `Rune in {field}`)
	end
	State.Humanoid:Move(Vector3.zero, false)

	if died() or stopped() or away() > PRESS_RANGE + 3 or not rune.Model then
		return false
	end

	--it could have been used or changed while walking
	const kind = Happenings.FindKind(field)
	Happenings.RetryAt[entry.ID] = nil
	const again, again_change = Happenings.FindRune(kind)
	Happenings.RetryAt[entry.ID] = os.clock() + RETRY_SECONDS
	if again ~= rune or again_change ~= change then
		return false
	end

	Remotes.Button("Runes", nil, Player, rune.Model :: Instance)
	if change then
		return true
	end

	WaitWhile(function()
		return not stopped() and State.Humanoid.Health > 0 and not Items.Anomaly[kind]
	end, START_SECONDS)

	const started = Items.Anomaly[kind] ~= nil
	if started then
		console.Log("Activated the Rune in", field)
	elseif not stopped() then
		console.Warn("The Rune in", field, "did not start an anomaly")
	end
	return started
end

Manager.Add("runes", function()
	--runes can't be used during a Robo Bear Challenge
	if os.clock() < next_check or Manager.EnabledTasks.rbc then
		return true
	end
	next_check = os.clock() + CHECK_SECONDS

	--the one that is running first, it doesn't wait
	for _, kind in Happenings.Kinds do
		const data = if Happenings.IsWanted(kind) then Happenings.Anomaly(kind) else nil
		if data then
			next_check = 0
			QuestNote.Find({ "Runes" }, { kind })
			if fight(data) and not data.Folder.Parent then
				const console = assert(State.Console)
				console.Log("Finished", level_name(data))
				Loot(data.Field, LOOT_SECONDS, LOOT_QUIET_SECONDS)
			end
			return false
		end
	end

	for _, kind in Happenings.Kinds do
		if Happenings.IsWanted(kind) then
			const rune, change = Happenings.FindRune(kind)
			if rune then
				QuestNote.Find({ "Runes" }, { kind })
				press(rune, Happenings.Fields[kind], change)
				next_check = 0
				return false
			end
		end
	end
	return true
end, nil, { "Passive" })

Manager.EnabledTasks.runes = true

const function refresh()
	next_check = 0
	const task1 = State.Task1
	if task1 and task1.Name == "runes" then
		Context.Cancelled = true
	end
end

for _, id in { "runes", "runes_bl", "runes_change" } do
	Config.OnChange(id, refresh)
end

return nil
