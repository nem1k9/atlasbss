const Types = require("@s/types")
const Manager = require("@s/core/manager")
const QuestNote = require("@s/features/quest_note")

const Config = require("@s/core/config")
const StateConfig = Config.State
const ConfigValues = Config.Values

const State = require("@s/state")
const Player = require("@s/services").LocalPlayer
const Items = require("@s/listeners/state").Items

const Remotes = require("@s/remotes")
const Event = Remotes.Event

const Move = require("@s/movement").Move
const Shops = require("@s/movement/shops")
const Field = require("@s/movement/field")
const Equip = require("@s/features/equipment").Equip
const Toys = require("@s/features/toys")

const RBC = require("@s/features/rbc")
const StateRBC = RBC.State
const Wanted = require("@s/features/rbc_wants").Wanted
const Materials = require("@s/features/rbc_materials")
const Constants = require("@s/utils/constants/rbc")

const ReplicatedStorage = game:GetService("ReplicatedStorage")
const HiveCombosModule = ReplicatedStorage.HiveCombos
const HiveCombos = require(HiveCombosModule) :: any
const RoboBearGui = require(ReplicatedStorage.Gui.RoboBearGui) :: any

require("@s/listeners/events/rbc")
require("@s/listeners/events/cog_amulet")

--the game ignores clicks right after a menu opens
const MENU_DELAY = 0.5
const START_TIMEOUT = 15
const MAX_START_ATTEMPTS = 4
const GOLD_COG_TIME = 150
--it can belong to another player, then it never dies
const GOLD_COG_MAX_CHASE = 60
const UNKNOWN_MENU_TIME = 5
const NO_ROUND_TIME = 10
const TOY_RETRY_TIME = 180
--left over cogs are lost, but drives get more expensive with each one
const DRIVE_HONEY_SHARE = 0.01

const ROUND_TIME = 300
const EQUIP_TIME = 60
const CONVERT_LATE_TIME = 210
const HONEY_LATE_TIME = 150
const LAST_CHANCE_TIME = 250

const ScreenGui = Player.PlayerGui.ScreenGui

local next_action = 0
local others_can_run = false
local next_pass = 0
local notified: string?
local unknown_since: number?
local no_round_since: number?
local quitting = false

const function wait_for(seconds: number, let_others_run: boolean?)
	next_action = os.clock() + seconds
	others_can_run = let_others_run == true
end

--- Shows each message once until something else happens
const function notify(message: string)
	if notified ~= message then
		notified = message
		const show = assert(State.Notify)
		show("Robo Bear Challenge", message, { Type = "warning", Persistent = true })
	end
end

const function status(message: string)
	QuestNote.Find({ "RBC" })
	const console = assert(State.Console)
	console.Status(true, message)
end

const function get_prompt(): GuiObject?
	const prompt = ScreenGui:FindFirstChild("RoboBearPrompt")
	return if prompt and prompt:IsA("GuiObject") and prompt.Visible then prompt else nil
end

const function menu_open(): boolean
	return get_prompt() ~= nil
end

const function get_round_box(): GuiObject?
	const box = ScreenGui:FindFirstChild("RBChallengeInfo", true)
	return if box and box:IsA("GuiObject") and box.Visible then box else nil
end

--- After rejoining between two rounds the data can still say that one is running
const function round_missing(now: number): boolean
	if StateRBC.RoundStart or get_round_box() then
		no_round_since = nil
		return false
	end

	const since = no_round_since or now
	no_round_since = since
	return now - since > NO_ROUND_TIME
end

--- Seconds since the round started
const function get_elapsed(): number
	const start = StateRBC.RoundStart
	if start then
		return workspace.ServerTime.Value - start
	end

	--the script was started during the round
	const box = get_round_box()
	const label = if box then box:FindFirstChild("TimeLabel", true) else nil
	const left = if label and label:IsA("TextLabel") then RBC.ParseTimer(label.Text) else nil
	return if left then ROUND_TIME - left else ROUND_TIME
end

--- Reads a menu that opened before the script started
const function read_menu(challenge: Types.RBCChallenge?): boolean
	const prompt = get_prompt()
	if not prompt then
		return false
	end

	const function showing(name: string): GuiObject?
		const screen = prompt:FindFirstChild(name, true)
		return if screen and screen:IsA("GuiObject") and screen.Visible then screen else nil
	end

	const now = os.clock()
	if showing("EndScreen") then
		RBC.SetPhase("end", nil, nil, now)
		return true
	elseif not challenge then
		return false
	end

	if showing("UpgradeSelectScreen") and type(challenge.ActiveUpgradeOptions) == "table" then
		RBC.SetPhase("upgrade", challenge.ActiveUpgradeOptions, nil, now)
		return true
	end

	if showing("BeeSelectScreen") then
		const options = debug.getupvalue(RoboBearGui.ShowBeeOptions, 2)
		if type(options) == "table" then
			RBC.SetPhase("bee", options, nil, now)
			return true
		end
	end

	const quests = showing("QuestSelectScreen")
	if not quests then
		return false
	end

	const options = {}
	for i = 1, 2 do
		const button = quests:FindFirstChild("Button" .. i, true)
		const reward = if button then button:FindFirstChild("RewardLbl") else nil
		if not button or not reward or not reward:IsA("TextLabel") then
			return false
		end

		const tasks: { Types.RBCQuestTask } = {}
		for n = 1, 3 do
			const label = button:FindFirstChild("TaskLbl" .. n)
			if label and label:IsA("TextLabel") and label.Visible then
				const parsed = RBC.ParseTask(label.Text, Field.AllFields)
				if parsed then
					table.insert(tasks, parsed)
				end
			end
		end
		options[i] = { Tasks = tasks, Reward = tonumber(string.match(reward.Text, "%d+")) }
	end

	--the number of rerolls isn't known here, so it doesn't reroll
	RBC.SetPhase("quest", options, nil, now)
	return true
end

--- A new amulet can replace this one, so it has to be answered first
const function amulet_waiting(): boolean
	const popup = ScreenGui:FindFirstChild("RewardsPopUp")
	if not popup or not popup:IsA("GuiObject") or not popup.Visible then
		return false
	end

	const frame = popup:FindFirstChild("AmuletFrame")
	const info = if frame then frame:FindFirstChild("InfoNew") else nil
	return info ~= nil and info:IsA("TextLabel") and info.Text ~= ""
end

const function field_available(name: string): boolean
	return Field.FieldNames[name] == true
end

const function zone_color(name: string): string?
	const color = Field.FieldColors[name]
	return if color then RBC.NormalColor(color) else nil
end

const function has_boss(name: string): boolean
	return name == "Stump Field" and Remotes.IsMobReady("StumpSnail")
		or name == "Coconut Field" and Remotes.IsMobReady("CoconutCrab")
		or name == "Mountain Top Field" and Items.Mondo ~= nil
end

const function best_field(color: string): string?
	const chosen = if color == "Blue"
		then StateConfig.rbc_best_blue_field
		elseif color == "Red" then StateConfig.rbc_best_red_field
		else StateConfig.rbc_best_white_field
	const list: { string } = if color == "Blue"
		then Field.ListBlue()
		elseif color == "Red" then Field.ListRed()
		else Field.ListWhite()

	if field_available(chosen) then
		return chosen
	end

	--the last ones need the most bees
	for i = #list, 1, -1 do
		if field_available(list[i]) and not has_boss(list[i]) then
			return list[i]
		end
	end
	return nil
end

const MONSTER_MODELS: { [string]: string? } = {
	["Golden Cogmower"] = "Gold Cogmower",
}

--- Field of the nearest one, only counts unlocked fields
const function find_monster(name: string, ignored: { [Instance]: boolean? }?): (string?, Instance?)
	const model_name = MONSTER_MODELS[name] or name
	const pos = State.Root.Position
	local best: string?
	local best_model: Instance?
	local best_distance = math.huge

	for _, model in workspace:GetChildren() do
		if model.Name ~= model_name or not model:IsA("Model") or ignored and ignored[model] then
			continue
		end

		const part = model.PrimaryPart
		const distance = if part then (part.Position - pos).Magnitude else math.huge
		if part and distance < best_distance then
			const field = Field.Find(part.Position)
			if field and field_available(field) then
				best, best_model, best_distance = field, model, distance
			end
		end
	end
	return best, best_model
end

const function monster_field(name: string): string?
	const field = find_monster(name)
	return field
end

const chase_times: { [Instance]: number? } = setmetatable({}, { __mode = "k" }) :: any
const ignored_cogs: { [Instance]: boolean? } = setmetatable({}, { __mode = "k" }) :: any

const function gold_cog_field(round: number, elapsed: number): string?
	if
		not Wanted.GoldCog and not (StateConfig.rbc_gold_cog and round <= StateConfig.rbc_gold_cog_max)
		or elapsed > GOLD_COG_TIME
	then
		return nil
	end

	const field, model = find_monster("Golden Cogmower", ignored_cogs)
	if not field or not model then
		return nil
	end

	const first = chase_times[model] or os.clock()
	chase_times[model] = first
	if os.clock() - first > GOLD_COG_MAX_CHASE then
		ignored_cogs[model] = true
		return nil
	end
	return field
end

const field_options = {
	available = field_available,
	best = best_field,
	monster = monster_field,
}

const function choose_quest(challenge: Types.RBCChallenge)
	const options = StateRBC.Options
	const reroll = RBC.ShouldRerollQuest(options, StateConfig, challenge, StateRBC.MaxRerolls, zone_color, Wanted)
	const choice = RBC.ChooseQuest(options, StateConfig, challenge.Round, field_available, zone_color, Wanted) or 1

	RBC.Answered(os.clock())
	if reroll then
		Event.RoboBearReroll()
	else
		Event.RoboBearQuestSelect(choice)
	end
end

--- Slots of the combos that are in the hive
const function get_combos(data: Types.ClientStatCache): { { { number } } }
	const saved = data.HiveCombos
	const combos = {}

	--just a bonus, an update of the game shouldn't stop the challenge
	const ok, err = pcall(function()
		const list =
			Remotes.SecureCall(HiveCombos.FromSaved, HiveCombosModule, if saved then saved.Active or {} else {})
		for _, combo in list do
			if type(combo.Slots) == "table" and #combo.Slots > 0 then
				table.insert(combos, combo.Slots)
			end
		end
	end)

	if not ok then
		const console = assert(State.Console)
		console.Warn("Couldn't read the hive combos:", err)
	end
	return combos
end

const function number_setting(id: string, default: number): number
	const value = ConfigValues[id]
	return if type(value) == "number" then value else default
end

const function has_upgrade(challenge: Types.RBCChallenge, name: string): boolean
	for _, upgrade in challenge.ActiveUpgrades or {} do
		if upgrade[1] == name then
			return true
		end
	end
	return false
end

const function digital_inactive(data: Types.ClientStatCache, challenge: Types.RBCChallenge): boolean
	if not Remotes.StatTools.HasEventBee(data, "Digital") then
		return false
	end

	for x, column in challenge.ActiveBees or {} do
		for y in column do
			const bee = Remotes.StatTools.GetBeeFile(data, x, y)
			if bee and bee.Type == "Digital" then
				return false
			end
		end
	end
	return true
end

const function choose_bee(data: Types.ClientStatCache, challenge: Types.RBCChallenge)
	const active = (challenge.ActiveBees or {}) :: any
	const choice, digital = RBC.ChooseBee(StateRBC.Options, StateConfig.rbc_preset, {
		get = function(option)
			const bee = Remotes.StatTools.GetBeeFile(data, option[1], option[2])
			const info = if bee then Remotes.BeeTypes:Get(bee.Type) else nil
			return bee, if info then info.ColorType else nil
		end,
		priority = function(name)
			return number_setting(Constants.BeeID(name), 0)
		end,
		combos = get_combos(data),
		active = function(x, y)
			const column = active["x" .. x]
			return column ~= nil and column["y" .. y] ~= nil
		end,
		want_combos = Wanted.HiveCombos or has_upgrade(challenge, "Monetize") or has_upgrade(challenge, "Multi-Core"),
	})

	const rerolls = challenge.RoundBeeRerolls or 0
	const reroll = StateConfig.rbc_reroll_bees
		and not digital
		and StateRBC.Retries == 0
		and rerolls < StateConfig.rbc_reroll_bees_max
		and (data.Eggs.Cog or 0) >= RBC.RerollCost(rerolls, challenge.Round)
		and digital_inactive(data, challenge)

	RBC.Answered(os.clock())
	if reroll then
		Event.RoboBearReroll()
	else
		Event.RoboBearBeeSelect(choice or 1)
	end
end

const function choose_upgrade(data: Types.ClientStatCache, challenge: Types.RBCChallenge, skip: boolean)
	const cogs = data.Eggs.Cog or 0
	const rerolls = challenge.RoundUpgradeRerolls or 0
	const options = StateRBC.Options
	local choice: number?
	local lock: number?
	local reroll = false

	--if the game ignored the last purchase just start the round
	if not skip and StateRBC.Retries == 0 then
		choice, lock = RBC.ChooseUpgrade(options, challenge, cogs, StateConfig, {
			upgrades = Remotes.RBCUpgrades.GetUpgrades(),
			priority = function(name)
				return number_setting(Constants.UpgradeID(name), 1)
			end,
			zone_color = zone_color,
			wanted = Wanted.Upgrades,
		})

		local searching = false
		for name in Wanted.Upgrades do
			searching = searching or not has_upgrade(challenge, name)
		end

		reroll = StateConfig.rbc_reroll_upgrades
			and not lock
			and (StateRBC.Bought == true or searching)
			and rerolls < StateConfig.rbc_reroll_upgrades_max
			and cogs >= RBC.RerollCost(rerolls, challenge.Round)
	end

	RBC.Answered(os.clock())
	if lock and options[lock][3] ~= true then
		--keeps it for the next round
		options[lock][3] = true
		Event.RoboBearUpgradeLock(lock, true)
		task.wait(0.3)
	end

	if choice then
		StateRBC.Bought = true
		Event.RoboBearUpgradeSelect(choice)
	elseif reroll then
		Event.RoboBearReroll()
	else
		Event.RoboBearRoundStart()
	end
end

--- Returns false if there's no pass to start with
const function buy_pass(data: Types.ClientStatCache): boolean
	const now = os.clock()
	if not StateConfig.rbc_buy_pass or now < next_pass then
		return false
	end

	const toy = workspace.Toys:FindFirstChild("Robo Pass Dispenser")
	const platform = if toy then toy:FindFirstChild("Platform") else nil
	const cost = if toy then toy:FindFirstChild("CostAmount") else nil
	const cost_type = if toy then toy:FindFirstChild("CostType") else nil

	if
		not toy
		or not platform
		or not platform:IsA("BasePart")
		or not cost
		or not cost:IsA("IntValue")
		or not cost_type
		or not cost_type:IsA("StringValue")
		or cost_type.Value ~= "Ticket"
		or (data.Eggs.Ticket or 0) < cost.Value
	then
		return false
	end

	status("Buying a Robo Pass")
	if not Move(platform.Position, toy.Name) then
		wait_for(5)
		return true
	end

	const text, color = Remotes.Button("Toys", true, Player, toy)
	if text and color ~= "Red" then
		Remotes.Button("Toys", nil, Player, toy)
		next_pass = now + math.max(StateConfig.rbc_pass_cooldown * 60, 5)
	else
		next_pass = now + 60
	end

	wait_for(3)
	return true
end

const drive_times: { [string]: number? } = {}
--- Buys one of each, or as many as possible when the challenge is about to end
const function buy_drive(data: Types.ClientStatCache, ending: boolean): boolean
	const honey = Player.CoreStats.Honey.Value
	const max_honey = if ending then honey * DRIVE_HONEY_SHARE else honey

	for _, name in { "Glitched", "Blue", "Red", "White" } do
		const last = drive_times[name]
		if
			StateConfig.rbc_buy_drives[name]
			and (not last or os.clock() - last > 60)
			and RBC.CanBuyDrive(name, data, max_honey, if ending then 5 else 1)
		then
			drive_times[name] = os.clock()
			status(`Buying a {name} Drive`)

			if Move(Shops.DigitalBeeShop, "Digital Bee Shop") then
				const purchase: Types.PurchaseData = {
					Type = `Robo Bear {name} Drive`,
					Category = "Bundle",
					Amount = 1,
				}
				--the next one doesn't have to wait
				if Event.ItemPackageEvent("Purchase", purchase) and ending then
					drive_times[name] = nil
				end
			end

			wait_for(1)
			return true
		end
	end
	return false
end

const BOOSTERS: { [string]: string } = {
	Blue = "Blue Field Booster",
	Red = "Red Field Booster",
	White = "Field Booster",
}
const toy_times: { [string]: number? } = {}

--- Uses the booster and the sticker stack before the round, so it doesn't cost any of its time
const function use_toy(data: Types.ClientStatCache, round: number): boolean
	const wanted = {}
	if StateConfig.rbc_boosters and round >= StateConfig.rbc_boosters_round then
		table.insert(wanted, BOOSTERS[StateConfig.rbc_preset])
	end
	if StateConfig.rbc_stacker and round >= StateConfig.rbc_stacker_round then
		table.insert(wanted, "Sticker Stack")
	end

	for _, name in wanted do
		const last = toy_times[name]
		const toy = workspace.Toys:FindFirstChild(name)
		const platform = if toy then toy:FindFirstChild("Platform") else nil

		if
			toy
			and platform
			and platform:IsA("BasePart")
			and (not last or os.clock() - last > TOY_RETRY_TIME)
			and Toys.GetCooldown(name, toy, data) <= 0
		then
			toy_times[name] = os.clock()
			Toys.DoToy(name, { Instance = toy, Position = platform.Position })
			return true
		end
	end
	return false
end

local failed_walks = 0

const function talk_to_robo_bear(message: string): boolean
	if StateRBC.Attempts >= MAX_START_ATTEMPTS then
		StateRBC.Attempts = 0
		notify("Couldn't start a round. Talk to Robo Bear yourself to see what they say, trying again in 2 minutes")
		wait_for(120, true)
		return true
	end

	const npc = workspace.NPCs:FindFirstChild("Robo Bear")
	const platform = if npc then npc:FindFirstChild("Platform") else nil
	if not npc or not platform or not platform:IsA("BasePart") then
		notify("Robo Bear isn't in this server's map, looking again in 15 seconds")
		wait_for(15, true)
		return true
	end

	status(message)
	if not Move(platform.Position, "Robo Bear") then
		--toggling something also stops the walk
		if not State.Context.Cancelled then
			failed_walks += 1
		end

		if failed_walks >= MAX_START_ATTEMPTS then
			failed_walks = 0
			notify("Couldn't walk to Robo Bear, trying again in 1 minute. Standing next to them first can help")
			wait_for(60, true)
			return true
		end
		wait_for(1)
		return false
	end

	failed_walks = 0
	StateRBC.Starting = true
	StateRBC.StartedAt = os.clock()
	StateRBC.Attempts += 1

	--menus picks the option
	Remotes.Button("NPCs", nil, Player, npc)
	return false
end

const function equip(round: number): boolean
	const color = string.lower(StateConfig.rbc_preset)

	for _, kind in { "mask", "tool" } do
		const item = ConfigValues[`rbc_{color}_{kind}`]
		const min_round = ConfigValues[`rbc_{kind}_min_round`]

		if
			ConfigValues[`rbc_{kind}`] == true
			and type(item) == "string"
			and type(min_round) == "number"
			and round >= min_round
			and not State.Character:FindFirstChild(item)
			and not Equip(item)
		then
			return false
		end
	end
	return true
end

const function run_convert(context: Types.Context, continue_convert: () -> boolean): boolean
	for _, task in Manager.Fallback do
		if task.Name == "convert" then
			return task.FN(context, continue_convert) == true
		end
	end
	return true
end

--- Returns false if it converted, the quest has to be checked again after
const function convert_for_round(
	context: Types.Context,
	quest: Types.RBCQuest,
	progress: { [number]: { number } },
	elapsed: number
): boolean
	const stats = Player.CoreStats
	const pollen = stats.Pollen.Value
	const capacity = stats.Capacity.Value
	const convert, honey, only = RBC.ConvertLeft(quest, progress)
	const left = convert + honey

	--the bag is full, nothing more can be collected
	if pollen >= capacity * 0.98 then
		run_convert(context, function()
			return stats.Pollen.Value > 0
		end)
		return false
	end

	if left <= 0 or pollen <= 0 then
		return true
	end

	--walking back for a bit of pollen is only worth it at the end
	const enough = pollen >= math.min(left, capacity * 0.1) or elapsed > LAST_CHANCE_TIME
	local go
	if convert > 0 then
		go = pollen >= convert or only and enough and elapsed > CONVERT_LATE_TIME
	else
		--honey tokens count too, so only go when they're too slow
		go = only and (pollen >= honey or enough and elapsed > HONEY_LATE_TIME)
	end

	if not go then
		return true
	end

	run_convert(context, function()
		const now = Remotes.QuestProgress(quest.Tasks, Remotes.Cache())
		const convert2, honey2 = RBC.ConvertLeft(quest, now)
		return stats.Pollen.Value > 0 and convert2 + honey2 > 0
	end)
	return false
end

const function play_round(
	context: Types.Context,
	data: Types.ClientStatCache,
	challenge: Types.RBCChallenge
): boolean | string
	const quest = challenge.ActiveQuest
	if not quest or #quest.Tasks == 0 then
		return false
	end

	const round = challenge.Round
	if StateConfig.rbc_quit_at_round and RBC.Completed(challenge, false) >= StateConfig.rbc_disable_at_round_min then
		status("Quitting RBC")
		Event.RoboBearRoundEnd(true)
		quitting = true
		wait_for(3)
		return false
	end

	const elapsed = get_elapsed()
	const gold_field = gold_cog_field(round, elapsed)

	const progress = Remotes.QuestProgress(quest.Tasks, data)
	if not gold_field and RBC.QuestDone(quest, progress) then
		status(`Finishing RBC round {round}`)
		Event.RoboBearRoundEnd(false)
		wait_for(3)
		return false
	end

	if elapsed < EQUIP_TIME and not equip(round) then
		return false
	end

	if StateConfig.rbc_materials then
		Materials.Run(data, round, elapsed)
	end

	if not gold_field and not convert_for_round(context, quest, progress, elapsed) then
		return false
	end

	const field = gold_field or RBC.ChooseField(quest, progress, StateConfig.rbc_preset, field_options)
	if not field then
		notify("No unlocked field works for this quest")
		return true
	end

	if field ~= State.FieldName then
		Field.Set(field, true, true)
	end

	--done above, the normal one also converts the balloon
	context.IgnoreConvert = true

	if StateConfig.rbc_precise and round >= StateConfig.rbc_precise_min then
		context.MaintainPrecise = true
	end

	if StateConfig.rbc_mask and round >= StateConfig.rbc_mask_min_round then
		--or the convert mask task would swap it back
		context.IgnoreMask = true
	end

	for i, task in quest.Tasks do
		const done = progress[i]
		if (task.Type == "Collect Tokens" or task.Type == "Make Honey") and not (done and done[1] >= 1) then
			--also collect honey tokens
			context.Loot2 = true
			break
		end
	end

	if StateConfig.rbc_goo_method == "Gumdrops" then
		for i, task in quest.Tasks do
			const done = progress[i]
			if task.Type == "Collect Goo" and not (done and done[1] >= 1) then
				context.Gumdrops = true
				Manager.EnabledTasks.materials = true
				break
			end
		end
	end

	status(if gold_field then `RBC round {round}: Golden Cogmower in {field}` else `RBC round {round}: {field}`)
	return "farm"
end

Manager.Add("rbc", function(context)
	const data = Remotes.Cache()
	const active = RBC.Active(data)
	--a lost one can stay in the data
	const challenge = if active and active.RoundState ~= "Lost" then active else nil
	const now = os.clock()

	if now < next_action and not (others_can_run and StateRBC.Phase) then
		return others_can_run
	end

	--somebody answered the menu while auto rbc was off
	if StateRBC.Phase and now - StateRBC.PhaseAt > UNKNOWN_MENU_TIME and not menu_open() then
		RBC.ClearMenu()
	end

	if StateRBC.Phase == "end" then
		if now - StateRBC.PhaseAt < MENU_DELAY then
			return false
		end

		RBC.ClearMenu()
		status("RBC is over, claiming the rewards")
		no_round_since = nil
		Event.RoboBearClaimRewards()
		Remotes.CloseRBCPrompt()
		wait_for(3)

		if quitting and StateConfig.rbc_disable_at_round then
			notify("Quit the challenge, turned Auto RBC off")
			Config.Set("rbc_enabled", false)
		end
		quitting = false
		return false
	end

	--menus come first, the round state isn't reliable while one is open
	const in_menu = StateRBC.Phase ~= nil or menu_open()
	const min_round = StateConfig.rbc_disable_at_round_min
	const running = challenge ~= nil and not in_menu and RBC.Running(challenge)
	const reached = challenge ~= nil and RBC.Completed(challenge, in_menu) >= min_round

	--right after talking to robo bear it's still the last round's state
	if
		reached
		and not running
		and not StateRBC.Starting
		and StateConfig.rbc_disable_at_round
		and not StateConfig.rbc_quit_at_round
	then
		notify(`Finished round {min_round}, turned Auto RBC off`)
		Config.Set("rbc_enabled", false)
		return true
	end

	if in_menu then
		if not StateRBC.Phase and not RBC.Recover(now) then
			const since = unknown_since or now
			unknown_since = since

			--the prompt can stay for a moment after a menu closes
			const wait = if StateRBC.Sent then UNKNOWN_MENU_TIME * 6 else UNKNOWN_MENU_TIME
			if not StateRBC.Sent and now - since > 1 and read_menu(challenge) then
				unknown_since = nil
			elseif now - since > wait then
				notify("Pick this one yourself, Auto RBC continues from the next menu")
			end
			return false
		end
		unknown_since = nil

		if not challenge or now - StateRBC.PhaseAt < MENU_DELAY then
			return false
		end

		const phase = StateRBC.Phase
		if phase == "quest" then
			choose_quest(challenge)
		elseif phase == "bee" then
			choose_bee(data, challenge)
		elseif phase == "upgrade" then
			choose_upgrade(data, challenge, reached)
		end
		return false
	end
	unknown_since = nil

	if StateRBC.Starting then
		if now - StateRBC.StartedAt < START_TIMEOUT then
			return false
		end
		StateRBC.Starting = nil
	end

	if Remotes.IsPlayerFrozen() then
		return false
	end

	if challenge and running and not round_missing(now) then
		return play_round(context, data, challenge)
	end

	if challenge then
		const next_round = RBC.NextRound(challenge)
		if
			buy_drive(data, reached and StateConfig.rbc_quit_at_round)
			or not reached and (not equip(next_round) or use_toy(data, next_round))
		then
			return false
		end
		return talk_to_robo_bear(`RBC round {challenge.Round} is over, starting the next one`)
	end

	if amulet_waiting() then
		notify("Keep or replace your amulet first, then Auto RBC starts the next challenge")
		return true
	end

	if not table.find(data.Quests.Completed, "Robo1") then
		notify(`{Player.Name} hasn't done the Repairing Robo Bear quest, it needs one of each drive`)
		return true
	end

	if (data.Eggs.RoboPass or 0) <= 0 then
		if buy_pass(data) then
			return false
		end
		notify(`{Player.Name} has no Robo Passes, Auto RBC starts once there is one`)
		return true
	end

	return talk_to_robo_bear("Starting RBC")
end)

const function refresh()
	next_action, next_pass = 0, 0
	notified = nil

	StateRBC.Starting = nil
	StateRBC.Attempts = 0
	failed_walks = 0

	Manager.Cancel("rbc", StateConfig.rbc_enabled, State.Task1, "Cancelled", true)
end

refresh()
Config.OnChange("rbc_enabled", refresh)
return nil
