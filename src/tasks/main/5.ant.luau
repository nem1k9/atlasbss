const Manager = require("@s/core/manager")
const QuestNote = require("@s/features/quest_note")
const Config = require("@s/core/config")
const StateConfig = Config.State
const State = require("@s/state")
const Context = State.Context

const Services = require("@s/services")
const WaitWhile = Services.WaitWhile

const Remotes = require("@s/remotes")
const Mobs = require("@s/listeners/state").Items.Mob

const Fight = require("@s/features/boss_fight")
const ToyButton = require("@s/features/toy_button")
const QuestMobs = require("@s/features/quest_mobs")

const TOY = "Ant Challenge"
const SHOP = "Ant Pass Dispenser"
const MIN_BEES = 20
const CHECK_SECONDS = 10
const RETRY_SECONDS = 300
const ROUND_SECONDS = 330
--the walls around the ant field
const MIN_Z, MIN_X, MAX_X = 564, 31, 157
const FIELD_CENTER = Vector3.new(95, 30, 592)
const FIELD_SIZE = Vector3.new(116, 0, 40)

--attack radius plus the way of a lunge
const KEEP: { [string]: number? } = {
	["Giant Ant"] = 18,
	["Army Ant"] = 12,
	["Flying Ant"] = 13,
}
const KEEP_DEFAULT = 9

local next_check = 0

const function eggs(name: string): number
	return Remotes.Cache().Eggs[name] or 0
end

const function inside(): boolean
	const pos = State.Root.Position
	return pos.Z > MIN_Z and pos.Z < 690 and pos.X > MIN_X and pos.X < MAX_X and math.abs(pos.Y - 30) < 40
end

const function busy(): boolean
	const toy = ToyButton.Get(TOY)
	const value = if toy then toy:FindFirstChild("Busy") else nil
	return value ~= nil and value:IsA("BoolValue") and value.Value
end

--ants and the lawn mower
const function threats(): { Fight.Threat }
	const list: { Fight.Threat } = {}
	for model in Mobs do
		if not model:IsA("Model") or not model.Parent or not string.find(model.Name, "Ant", 1, true) then
			continue
		end

		const root = Fight.RootOf(model)
		const humanoid = model:FindFirstChildOfClass("Humanoid")
		if root and root.Position.Z > MIN_Z and not (humanoid and humanoid.Health <= 0) then
			const name = string.match(model.Name, "^(.-) %(") or model.Name
			table.insert(list, { Root = root, Keep = KEEP[name] or KEEP_DEFAULT })
		end
	end

	const toy = ToyButton.Get(TOY)
	const obstacles = if toy then toy:FindFirstChild("Obstacles") else nil
	if obstacles then
		for _, obstacle in obstacles:GetChildren() do
			const part = if obstacle:IsA("BasePart")
				then obstacle
				elseif obstacle:IsA("Model") then obstacle.PrimaryPart or obstacle:FindFirstChildWhichIsA(
					"BasePart",
					true
				)
				else nil

			if part then
				const size = if obstacle:IsA("Model") then obstacle:GetExtentsSize() else part.Size
				table.insert(list, { Root = part, Keep = math.min(math.max(size.X, size.Z) / 2 + 5, 20) })
			end
		end
	end
	return list
end

--- Tickets only; the switch has to be on.
const function buy_pass(): boolean
	const console = assert(State.Console)
	console.Status(nil, "Buying an Ant Pass")
	const before = eggs("AntPass")

	if not ToyButton.Use(SHOP) then
		return false
	end
	return WaitWhile(function()
		return not Fight.Stopped() and eggs("AntPass") <= before
	end, 5) and eggs("AntPass") > before
end

const function can_buy(): boolean
	if not StateConfig.ant_buy_pass then
		return false
	end

	const shop = ToyButton.Get(SHOP)
	const kind = if shop then shop:FindFirstChild("CostType") else nil
	const cost = if shop then shop:FindFirstChild("CostAmount") else nil
	return kind ~= nil
		and kind:IsA("StringValue")
		and kind.Value == "Ticket"
		and cost ~= nil
		and cost:IsA("IntValue")
		and eggs("Ticket") >= cost.Value
end

const function challenge()
	const console = assert(State.Console)
	console.Status(nil, "Doing the Ant Challenge")
	local was_busy = busy()

	const result = Fight.Run({
		Center = FIELD_CENTER,
		Size = FIELD_SIZE,
		Threats = threats,
		Reach = math.huge,
		Done = function()
			const now_busy = busy()
			if was_busy and not now_busy then
				return true
			end
			was_busy = was_busy or now_busy
			return not inside()
		end,
		MaxSeconds = ROUND_SECONDS,
		EmptySeconds = ROUND_SECONDS,
		Material = "Ant Challenge",
		Roam = true,
	})

	if result == "died" then
		console.Warn("Died in the Ant Challenge")
	elseif result ~= "cancelled" then
		console.Log("Finished the Ant Challenge")
	end
end

Manager.Add("ant", function()
	--also after a restart in the middle of a round
	if inside() and busy() then
		challenge()
		next_check = os.clock() + CHECK_SECONDS
		return false
	end

	const now = os.clock()
	if now < next_check then
		return true
	end
	next_check = now + CHECK_SECONDS

	if not StateConfig.ant and not QuestMobs.Find(nil, "Ant") or State.Bees < MIN_BEES or Remotes.IsRbcRound() then
		return true
	end

	QuestNote.Find({ "Ant" })

	if eggs("AntPass") < 1 then
		if not can_buy() then
			next_check = now + 60
			return true
		end

		if not buy_pass() then
			if not Context.Cancelled then
				next_check = os.clock() + RETRY_SECONDS
			end
			return false
		end
	end

	const cooldown = ToyButton.Cooldown(TOY)
	if cooldown > 0 then
		next_check = os.clock() + math.clamp(cooldown, 5, 60)
		return true
	end

	const console = assert(State.Console)
	console.Status(nil, "Going to the Ant Challenge")

	if not ToyButton.Use(TOY) then
		if not Context.Cancelled then
			next_check = os.clock() + RETRY_SECONDS
		end
		return false
	end

	WaitWhile(function()
		return not Fight.Stopped() and not inside()
	end, 10)

	if inside() then
		challenge()
	elseif not Context.Cancelled then
		console.Warn("The Ant Challenge did not start")
		next_check = os.clock() + RETRY_SECONDS
	end
	return false
end, nil, { "Passive" })

const function refresh()
	next_check = 0
	Manager.Cancel("ant", StateConfig.ant or StateConfig.quest_enabled, State.Task1, "Cancelled", true)
end

refresh()
for _, id in { "ant", "ant_buy_pass" } do
	Config.OnChange(id, refresh)
end
Config.Subscribe("quest_enabled", refresh)

return nil
