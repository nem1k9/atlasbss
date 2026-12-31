const Manager = require("@s/core/manager")
const QuestNote = require("@s/features/quest_note")
const Config = require("@s/core/config")
const StateConfig = Config.State
const State = require("@s/state")
const Context = State.Context

const Player = require("@s/services").LocalPlayer
const Remotes = require("@s/remotes")
const Items = require("@s/listeners/state").Items
const Field = require("@s/movement/field")
const Movement = require("@s/movement")
const GetPath = require("@s/movement/pathfinding").GetPath
const Farm = require("@s/tasks").Farm

const Fight = require("@s/features/boss_fight")
const Loot = require("@s/features/loot")
const QuestMobs = require("@s/features/quest_mobs")

const CHECK_SECONDS = 3
const DIED_SECONDS = 900
const RETRY_SECONDS = 300
const NO_PATH_SECONDS = 1800
const TIMEOUT_SECONDS = 1800

--the buff has to last until we are there
const BABY_LOVE_LEFT = 10
const BABY_LOVE_FARM_SECONDS = 240
const BABY_LOVE_PAUSE = 600

--of the Tunnel Bear, if its spawner is missing
const DEFAULT_FALL = Vector3.new(403, 6, -46)

type Boss = {
	Name: string,
	Setting: string,
	Spawner: string,
	--- Where to walk to; it has to be on the walking mesh.
	Enter: Vector3,
	--- Where it is woken up if it does not come.
	Wake: Vector3?,
	Center: Vector3,
	Size: Vector3,
	--- Distance to keep: its attack radius plus what it moves during a lunge.
	Keep: number,
	Reach: number,
	MaxSeconds: number,
	BabyLove: boolean?,
	Oil: string?,
	Field: string?,
	--- There is no way to walk out.
	Trap: boolean?,
	--- The boss falls down in a tunnel along X.
	Tunnel: boolean?,
}

const BOSSES: { Boss } = {
	{
		--one hit kills, but it is slow and the tunnel is long: run past the place where it falls down
		--right away and then walk away from it to the far end
		Name = "Tunnel Bear",
		Setting = "tunnel_bear",
		Spawner = "TunnelBear",
		--right below the hole, a stop further inside is where it falls on the player
		Enter = Vector3.new(284, 6, -46),
		Center = Vector3.new(635, 6, -49),
		Size = Vector3.new(710, 0, 16),
		Keep = 28,
		Reach = 45,
		MaxSeconds = 170,
		BabyLove = true,
		Trap = true,
		Tunnel = true,
	},
	{
		Name = "King Beetle",
		Setting = "king_beetle",
		Spawner = "King Beetle Cave",
		Enter = Vector3.new(219, 2, 150),
		Wake = Vector3.new(182, 2, 208),
		Center = Vector3.new(180, 2, 194),
		Size = Vector3.new(120, 0, 100),
		Keep = 24,
		Reach = 32,
		MaxSeconds = 420,
		BabyLove = true,
	},
	{
		Name = "Coconut Crab",
		Setting = "crab",
		Spawner = "CoconutCrab",
		Enter = Vector3.new(-297, 69, 443),
		Wake = Vector3.new(-245, 69, 475),
		Center = Vector3.new(-254, 69, 469),
		Size = Vector3.new(110, 0, 74),
		Keep = 33,
		Reach = 50,
		MaxSeconds = 900,
		Oil = "crab_oil",
		Field = "Coconut Field",
	},
}

const blocked_until: { [string]: number? } = {}
local next_check = 0
local next_love_farm = 0

const function wanted(boss: Boss): boolean
	return (StateConfig :: any)[boss.Setting] == true or QuestMobs.Wanted(boss.Name)
end

const function baby_love_left(): number
	const tile = Remotes.GetBuffTile("Baby Love")
	return if tile then tile.TimerStart + tile.TimerDur - workspace:GetServerTimeNow() else 0
end

--- Farms as usual but goes for every Baby Love token first; false when it was cancelled.
const function farm_baby_love(boss: Boss): boolean
	const field = State.FarmingFieldName or StateConfig.field
	Field.Set(field)

	const console = assert(State.Console)
	QuestNote.Find({ "Mob" }, { boss.Name })
	console.Status(nil, "Farming Baby Love for", boss.Name)
	const start = os.clock()

	while os.clock() - start < BABY_LOVE_FARM_SECONDS and baby_love_left() < BABY_LOVE_LEFT do
		task.wait()
		if State.Humanoid.Health <= 0 or Fight.Stopped() then
			return false
		end

		local found = false
		const bucket = Items.Field[field]
		if bucket and Field.Find(State.Root.Position) == field then
			for id, token in bucket.BuffToken do
				if token and token.Name == "Baby Love" then
					Context.Cancelled2 = nil
					Movement.FarmParticle(token.Pos, 4, bucket.BuffToken, id, true)
					found = true
					break
				end
			end
		end

		if not found then
			Farm()
			if Context.Cancelled then
				return false
			end
		end
	end
	return true
end

--- Half of the size along the X and Z axes of the map
const function half_size(part: BasePart): (number, number)
	const size = part.Size / 2
	const right, up, look = part.CFrame.RightVector, part.CFrame.UpVector, part.CFrame.LookVector
	return math.abs(right.X) * size.X + math.abs(up.X) * size.Y + math.abs(look.X) * size.Z,
		math.abs(right.Z) * size.X + math.abs(up.Z) * size.Y + math.abs(look.Z) * size.Z
end

--- The walls of the tunnel, it gets longer with some upgrades. The saved values are used if a part is missing.
const function tunnel_area(boss: Boss): (Vector3, Vector3)
	const decorations = workspace:FindFirstChild("Decorations")
	const folder = if decorations then decorations:FindFirstChild("TrapTunnel") else nil
	const front = if folder then folder:FindFirstChild("FrontWall") else nil
	const back = if folder then folder:FindFirstChild("BackWall") else nil
	const floor = if folder then folder:FindFirstChild("Floor") else nil

	const center, size = boss.Center, boss.Size
	local west, east = center.X - size.X / 2, center.X + size.X / 2
	local z, half_z = center.Z, size.Z / 2

	if front and back and front:IsA("BasePart") and back:IsA("BasePart") then
		const x1, x2 = front.Position.X, back.Position.X
		if x1 < boss.Enter.X and x2 > boss.Enter.X + 200 then
			west, east = x1 + half_size(front) + 2, x2 - half_size(back) - 2
		end
	end
	if floor and floor:IsA("BasePart") then
		const _, half = half_size(floor)
		if math.abs(floor.Position.Z - z) < 20 and half > 6 and half < 40 then
			z, half_z = floor.Position.Z, half - 2
		end
	end
	return Vector3.new((west + east) / 2, center.Y, z), Vector3.new(east - west, 0, half_z * 2)
end

const function kill(boss: Boss)
	const console = assert(State.Console)
	const start = os.clock()

	const function block(seconds: number)
		blocked_until[boss.Name] = os.clock() + seconds
	end

	const function alive(): boolean
		return Remotes.IsMobReady(boss.Spawner)
	end

	--walking without a path would reset the character
	if
		(State.Root.Position - boss.Enter).Magnitude > 9
		and not GetPath(State.Root.Position, boss.Enter, StateConfig.cannon, StateConfig.jump_shortcuts)
	then
		console.Warn("No path to", boss.Name)
		block(NO_PATH_SECONDS)
		return
	end

	QuestNote.Find({ "Mob" }, { boss.Name })
	console.Status(nil, "Going to", boss.Name)
	if boss.Field then
		Field.Set(boss.Field)
	end

	if not Movement.Move(boss.Enter, boss.Name) then
		if State.Humanoid.Health <= 0 then
			block(DIED_SECONDS)
		elseif not Context.Cancelled then
			block(RETRY_SECONDS)
		end
		return
	end

	console.Status(nil, "Killing", boss.Name)
	local center, size = boss.Center, boss.Size
	local fall: Vector3?, wake = nil, boss.Wake
	if boss.Tunnel then
		center, size = tunnel_area(boss)
		const spawners = workspace:FindFirstChild("MonsterSpawners")
		const spawner = if spawners then spawners:FindFirstChild(boss.Spawner) else nil
		fall = if spawner and spawner:IsA("BasePart") then spawner.Position else DEFAULT_FALL
		wake = fall + Vector3.new(boss.Keep + 5, 0, 0)
	end

	const result = Fight.Run({
		Center = center,
		Size = size,
		Tunnel = fall,
		Threats = function()
			const root = Fight.RootOf(Fight.FindMonster(boss.Name))
			return if root then { { Root = root, Keep = boss.Keep } } else {}
		end,
		Reach = boss.Reach,
		Done = function()
			return not alive() and not Fight.FindMonster(boss.Name)
		end,
		MaxSeconds = boss.MaxSeconds,
		EmptySeconds = 15,
		Wake = wake,
		Material = boss.Name,
		Oil = boss.Oil ~= nil and (StateConfig :: any)[boss.Oil] == true,
	})

	if result == "died" then
		--too strong for now, so farm for a while instead of walking straight back
		console.Warn("Died to", boss.Name)
		block(DIED_SECONDS)
	elseif result == "done" then
		console.Log("Killed", boss.Name, "in", math.floor(os.clock() - start), "seconds")
		if boss.Field then
			Loot(boss.Field, 40, 4)
		else
			Fight.Collect(center, size + Vector3.new(6, 0, 6), 40, 4)
		end
	elseif result == "timeout" then
		console.Warn(boss.Name, "takes too long, trying again later")
		block(TIMEOUT_SECONDS)
	elseif result ~= "cancelled" then
		console.Warn(boss.Name, "did not come")
		block(RETRY_SECONDS)
	end

	--same as the pathfinder does without a path, but without its error message
	if boss.Trap and result ~= "died" and not Fight.Stopped() and State.Humanoid.Health > 0 then
		State.Humanoid.Health = 0
		Player.CharacterAdded:Wait()
		task.wait(1)
	end
end

Manager.Add("bosses", function()
	const now = os.clock()
	if now < next_check then
		return true
	end
	next_check = now + CHECK_SECONDS

	if Remotes.IsRbcRound() then
		return true
	end

	for _, boss in BOSSES do
		if
			(blocked_until[boss.Name] or 0) > now
			or not wanted(boss)
			or boss.Field and not Field.FieldNames[boss.Field]
			or not Remotes.IsMobReady(boss.Spawner)
		then
			continue
		end

		if boss.BabyLove and StateConfig.baby_love and baby_love_left() < BABY_LOVE_LEFT then
			if not StateConfig.baby_love_farm or now < next_love_farm then
				--the buff is short, so look again right away
				next_check = now + 0.5
				continue
			end

			const ok = farm_baby_love(boss)
			if not ok then
				return false
			elseif baby_love_left() < BABY_LOVE_LEFT then
				next_love_farm = os.clock() + BABY_LOVE_PAUSE
				return false
			end
		end

		kill(boss)
		next_check = 0
		return false
	end
	return true
end, nil, { "Passive" })

const function refresh()
	next_check, next_love_farm = 0, 0
	table.clear(blocked_until)

	const enabled = StateConfig.tunnel_bear or StateConfig.king_beetle or StateConfig.crab or QuestMobs.Possible()
	Manager.Cancel("bosses", enabled, State.Task1, "Cancelled", true)
end

refresh()
for _, id in { "tunnel_bear", "king_beetle", "crab", "baby_love", "baby_love_farm" } do
	Config.OnChange(id, refresh)
end
QuestMobs.OnToggle(refresh)

return nil
