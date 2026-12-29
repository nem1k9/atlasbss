const Types = require("@s/types")
const Events = require("@s/remotes").Events
const Listeners = require("@s/core/listeners")
const Manager = require("@s/core/manager")

const State = require("@s/state")
const Context = State.Context

const Items = require("@s/listeners/state").Items
const Anomalies = Items.Anomaly
const Waves = Items.BrambleWave
const Thorns = Items.BrambleThorns
const Fireflies = Items.Firefly

const Happenings = require("@s/features/happenings")

type StartInfo = {
	End: number?,
	Status: string?,
	TokenPos: Vector3?,
}

--the event and the folder come in any order
const infos: { [string]: StartInfo? } = {}

--only stops tasks that are less important than this one
const function wake(name: string)
	const task1 = State.Task1
	const prio = Manager.Priorities[name]
	if task1 and prio and prio < task1.Priority and not Context.Passive then
		Context.Cancelled = true
	end
end

const function anomaly_added(folder: Instance)
	const kind = Happenings.KindByFolder[folder.Name]
	if not kind then
		return
	end

	const data: Types.AnomalyData = {
		Kind = kind,
		Field = Happenings.Fields[kind],
		Folder = folder,
	}

	const info = infos[kind]
	if info then
		data.End = info.End
		data.Status = info.Status
		data.TokenPos = info.TokenPos
	end

	Anomalies[kind] = data
	if Happenings.IsWanted(kind) then
		wake("runes")
	end
end

const function anomaly_removed(folder: Instance)
	const kind = Happenings.KindByFolder[folder.Name]
	const data = if kind then Anomalies[kind] else nil

	if kind and data and data.Folder == folder then
		Anomalies[kind] = nil
		infos[kind] = nil

		if kind == "Bramble" then
			table.clear(Waves)
			table.clear(Thorns)
		end
	end
end

const function on_start(kind: Types.AnomalyKind, message: any)
	const time_left = tonumber(message.TimeLeft) or tonumber(message.Duration)
	const info: StartInfo = {
		End = tonumber(message.EndTime) or if time_left then workspace:GetServerTimeNow() + time_left else nil,
		Status = if type(message.Status) == "string" then message.Status else nil,
		TokenPos = if typeof(message.TokenPos) == "Vector3" then message.TokenPos else nil,
	}
	infos[kind] = info

	const data = Anomalies[kind]
	if data then
		data.End = info.End
		data.Status = info.Status
		data.TokenPos = info.TokenPos
	end
end

const function on_wave(message: any)
	const from, dir = message.From, message.Dir
	const id, dist, speed, start = message.ID, message.Dist, message.Speed, message.Start

	if
		typeof(from) ~= "Vector3"
		or typeof(dir) ~= "Vector3"
		or type(id) ~= "number"
		or type(dist) ~= "number"
		or type(speed) ~= "number"
		or type(start) ~= "number"
	then
		return
	end

	const flat = Vector3.new(dir.X, 0, dir.Z)
	if flat.Magnitude < 0.01 then
		return
	end

	const real_speed = math.max(speed, 1)
	Waves[id] = { From = from, Dir = flat.Unit, Dist = math.max(dist, 1), Speed = real_speed, Start = start }

	const time_left = start + dist / real_speed - workspace:GetServerTimeNow()
	task.delay(math.clamp(time_left, 0, 30) + 0.5, function()
		const wave = Waves[id]
		if wave and wave.Start == start then
			Waves[id] = nil
		end
	end)
end

const function on_thorns(message: any)
	const id, start = message.Bramble, message.Start
	if type(id) ~= "number" or type(start) ~= "number" then
		return
	end

	const defaults: { [string]: number } = { Warn = 0.5, Out = 0.1, Hold = 0.2, Back = 0.1, Travel = 0.2 }
	local length = 0
	for key, default in defaults do
		length += tonumber(message[key]) or default
	end
	Thorns[id] = start + length
end

const function on_message(kind: Types.AnomalyKind, message: any)
	if type(message) ~= "table" then
		return
	end

	const action = message.Action
	if action == "Start" then
		on_start(kind, message)
	elseif action == "State" and kind == "Bamboo Shoots" then
		const data = Anomalies[kind]
		if data and type(message.Status) == "string" then
			data.Status = message.Status
		end
	elseif action == "Wave" then
		on_wave(message)
	elseif action == "ThornPulse" then
		on_thorns(message)
	end
end

for folder_name, kind in Happenings.KindByFolder do
	const event = (Events :: any):FindFirstChild(`{folder_name}Event`)
	if event and event:IsA("RemoteEvent") then
		Listeners.Add(
			`anomaly_{folder_name}`,
			event.OnClientEvent:Connect(function(message)
				on_message(kind, message)
			end)
		)
	end
end

const happenings = workspace:FindFirstChild("Happenings")
if happenings then
	Listeners.Add("happenings1", happenings.ChildAdded:Connect(anomaly_added))
	Listeners.Add("happenings2", happenings.ChildRemoved:Connect(anomaly_removed))

	for _, folder in happenings:GetChildren() do
		anomaly_added(folder)
	end
end

const npc_bees = workspace:FindFirstChild("NPCBees")
if npc_bees then
	const function bee_added(instance: Instance)
		if instance.Name == "Firefly" and instance:IsA("BasePart") then
			const first = next(Fireflies) == nil
			Fireflies[instance] = true

			--they come in groups, one of them is enough to stop what we are doing
			if first and Happenings.IsWanted("Fireflies") then
				wake("fireflies")
			end
		end
	end

	Listeners.Add("fireflies1", npc_bees.ChildAdded:Connect(bee_added))
	Listeners.Add(
		"fireflies2",
		npc_bees.ChildRemoved:Connect(function(instance)
			Fireflies[instance :: any] = nil
		end)
	)

	for _, instance in npc_bees:GetChildren() do
		bee_added(instance)
	end
end

return true
