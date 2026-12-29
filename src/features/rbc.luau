-- Decisions for the Robo Bear Challenge. Nothing in here touches the game, src/tasks/main/10.rbc.luau does.
-- Based on the RBC code in https://github.com/Chris12089/atlasbss/pull/46
const Types = require("@s/types")

export type RBCPhase = "quest" | "bee" | "upgrade" | "end"

export type RBCState = {
	--the menu waiting for an answer
	Phase: RBCPhase?,
	Options: { any },
	MaxRerolls: number?,
	PhaseAt: number,

	--the last answer, kept until the game reacts to it
	Sent: { Phase: RBCPhase, Options: { any }, MaxRerolls: number?, At: number }?,
	Retries: number,

	Starting: boolean?,
	StartedAt: number,
	Attempts: number,

	Bought: boolean?,
	--when the round started, in workspace.ServerTime
	RoundStart: number?,
}

--rounds from this one on count for the round quests
const WANTED_ROUND = 5
const LAST_ROUND = 25

const RESPONSE_TIMEOUT = 6
const MAX_RETRIES = 3

const State: RBCState = {
	Options = {},
	PhaseAt = 0,
	Retries = 0,
	StartedAt = 0,
	Attempts = 0,
}

const function ClearMenu()
	State.Phase = nil
	State.Options = {}
	State.MaxRerolls = nil
	State.Sent = nil
	State.Retries = 0
	State.Starting = nil
end

const function Reset()
	ClearMenu()
	State.Attempts = 0
	State.StartedAt = 0
	State.Bought = nil
	State.RoundStart = nil
end

const function SetPhase(phase: RBCPhase, options: { any }?, max_rerolls: number?, now: number)
	ClearMenu()
	State.Phase = phase
	State.Options = if type(options) == "table" then options else {}
	State.MaxRerolls = max_rerolls
	State.PhaseAt = now
	State.Attempts = 0

	if phase == "quest" then
		State.Bought = nil
		State.RoundStart = nil
	end
end

--- Call before sending an answer, the reply can be a new menu
const function Answered(now: number)
	const phase = State.Phase
	if phase then
		State.Sent = {
			Phase = phase,
			Options = State.Options,
			MaxRerolls = State.MaxRerolls,
			At = now,
		}
		State.Phase = nil
	end
end

--- Brings the last menu back if the game never reacted to the answer
const function Recover(now: number): boolean
	const sent = State.Sent
	if not sent or State.Phase or now - sent.At < RESPONSE_TIMEOUT or State.Retries >= MAX_RETRIES then
		return false
	end

	State.Phase = sent.Phase
	State.Options = sent.Options
	State.MaxRerolls = sent.MaxRerolls
	State.PhaseAt = now
	State.Sent = nil
	State.Retries += 1
	return true
end

const function Active(data: Types.ClientStatCache): Types.RBCChallenge?
	const log = data.RoboChallenges
	return if log then log.ActiveChallenge else nil
end

const function Running(challenge: Types.RBCChallenge): boolean
	const state = challenge.RoundState
	return state ~= nil and state ~= false and state ~= "Complete" and state ~= "Lost"
end

--- The round being played, or the one that starts next
const function NextRound(challenge: Types.RBCChallenge): number
	return if challenge.RoundState == "Complete" then challenge.Round + 1 else challenge.Round
end

--- Round is the finished round until the next one's menus open
const function Completed(challenge: Types.RBCChallenge, in_menu: boolean): number
	return if challenge.RoundState == "Complete" and not in_menu then challenge.Round else challenge.Round - 1
end

const function normal_color(color: string?): string
	return if color == "Blue" or color == "Red" then color else "White"
end

const function quest_color(quest: Types.RBCQuest, zone_color: (string) -> string?): string?
	for _, task in quest.Tasks do
		if task.Color then
			return normal_color(task.Color)
		end

		const zone = task.Zone
		const color = if zone then zone_color(zone) else nil
		if color then
			return color
		end
	end
	return nil
end

const function needs_convert(quest: Types.RBCQuest): boolean
	for _, task in quest.Tasks do
		if task.Type == "Convert Pollen" then
			return true
		end
	end
	return false
end

--- The tags a finished task counts for in "Complete RBC Quests", see Totals.RBC.QuestCompletions
const function TaskTags(task: Types.RBCQuestTask): { string }
	if task.Type ~= "Collect Pollen" then
		return { task.Type }
	end

	const tags = { "Collect Pollen" }
	if task.Zone then
		table.insert(tags, `Collect {task.Zone} Pollen`)
	end
	if task.Color then
		table.insert(tags, `Collect {task.Color} Pollen`)
	end
	return tags
end

--- How many tasks of the quest an active quest wants, and if one of them is a convert task
const function wanted_tasks(quest: Types.RBCQuest, wanted: Types.RBCWanted): (number, boolean)
	local count = 0
	local convert = false

	for _, task in quest.Tasks do
		for _, tag in TaskTags(task) do
			if wanted.Quests[tag] then
				count += 1
				convert = convert or task.Type == "Convert Pollen"
				break
			end
		end
	end
	return count, convert
end

const function ChooseQuest(
	options: { any },
	config: Types.StateConfig,
	round: number,
	available: (string) -> boolean,
	zone_color: (string) -> string?,
	wanted: Types.RBCWanted
): number?
	--finishing rounds matters more than cogs when a quest counts them
	const highest = config.rbc_highest_cog
		and round <= config.rbc_cog_max_round
		and not (wanted.Rounds and round >= WANTED_ROUND)
	local best: number?
	local best_score = -math.huge

	for i, option in options do
		if type(option) ~= "table" or type(option.Tasks) ~= "table" then
			continue
		end

		const quest = option :: Types.RBCQuest
		local score = quest.Reward or 0

		if not highest and quest_color(quest, zone_color) == config.rbc_preset then
			score += 1000
		end

		const count, wanted_convert = wanted_tasks(quest, wanted)
		score += count * 5000

		for _, task in quest.Tasks do
			if task.Zone and not available(task.Zone) then
				score -= 100000
			end
		end

		--going back to the hive takes too long
		if not wanted_convert and not (highest and config.rbc_cog_convert) and needs_convert(quest) then
			score -= 10000
		end

		if score > best_score then
			best = i
			best_score = score
		end
	end

	return best
end

const function ShouldRerollQuest(
	options: { any },
	config: Types.StateConfig,
	challenge: Types.RBCChallenge,
	max_rerolls: number?,
	zone_color: (string) -> string?,
	wanted: Types.RBCWanted
): boolean
	if
		not config.rbc_reroll_quests
		or challenge.Round < config.rbc_reroll_quests_min
		or not max_rerolls
		or (challenge.QuestRerolls or 0) >= max_rerolls
	then
		return false
	end

	for _, option in options do
		if type(option) ~= "table" or type(option.Tasks) ~= "table" then
			continue
		end

		if
			wanted_tasks(option, wanted) > 0
			or quest_color(option, zone_color) == config.rbc_preset and not needs_convert(option)
		then
			return false
		end
	end
	return #options > 0
end

--- RoboBearChallengeConstants.GetBeeRerollCost, the upgrade one is the same
const function RerollCost(rerolls: number, round: number): number
	const base = 4 + 8 * (round - 1) / 24
	return math.floor(base + base * 0.5 * rerolls + 0.5)
end

export type RBCBeeOptions = {
	--the bee and its color
	read get: (option: any) -> (Types.BeeFile?, string?),
	--0 to 10, from the settings
	read priority: (string) -> number,
	--slots of the hive's combos
	read combos: { { { number } } },
	--if a slot is already in the challenge
	read active: (x: number, y: number) -> boolean,
	--an active quest or upgrade needs hive combos
	read want_combos: boolean?,
}

--- 0 to 1, how much of a combo is active after adding the bee. 1 = it finishes the combo
const function combo_progress(x: number, y: number, options: RBCBeeOptions): number
	local best = 0
	for _, slots in options.combos do
		local found = false
		local count = 1

		for _, slot in slots do
			if slot[1] == x and slot[2] == y then
				found = true
			elseif options.active(slot[1], slot[2]) then
				count += 1
			end
		end

		if found then
			best = math.max(best, count / #slots)
		end
	end
	return best
end

--- "x3" and 3 are the same slot
const function slot_number(value: unknown): number
	return if type(value) == "string"
		then tonumber(string.match(value, "%d+")) or 0
		elseif type(value) == "number" then value
		else 0
end

--- Returns the best bee, and if the digital bee is one of the options
const function ChooseBee(list: { any }, preset: string, options: RBCBeeOptions): (number?, boolean)
	local best: number?
	local best_score = -math.huge
	local digital = false

	for i, option in list do
		if type(option) ~= "table" then
			continue
		end

		const bee, color = options.get(option)
		if not bee then
			continue
		end
		digital = digital or bee.Type == "Digital"

		--colorless bees have no color type
		const bee_color = normal_color(color)
		local score = (bee.Lvl or 0) + (if bee_color == preset then 1000 elseif bee_color == "White" then 500 else 0)
		score += options.priority(bee.Type) * 2000

		const progress = combo_progress(slot_number(option[1]), slot_number(option[2]), options)
		if options.want_combos then
			score += progress * (if progress >= 1 then 40000 else 5000)
		elseif progress >= 1 then
			score += 400
		end

		if score > best_score then
			best = i
			best_score = score
		end
	end

	return best, digital
end

const function upgrade_level(challenge: Types.RBCChallenge, name: string): number
	for _, upgrade in challenge.ActiveUpgrades or {} do
		if upgrade[1] == name then
			return upgrade[2]
		end
	end
	return 0
end

const WEIGHTS: { [string]: number? } = {
	PollenBonus = 1,
	BeeAttackMultiplier = 0.3,
	ContainerSpaceMultiplier = 0.15,
	BaseProductionRate = 0.1,
	PollenConversion = 0.5,
}
const COLORS: { [string]: boolean? } = { Blue = true, Red = true, White = true, Colorless = true }

--- Value the next level adds, negative if it makes the stat worse
const function mod_gain(mod: Types.RBCUpgradeMod, level: number, max_level: number): number
	const first = mod.MinValue or mod.Value
	if type(first) ~= "number" then
		return 0
	end

	const max = mod.MaxValue
	if level > 0 and type(max) == "number" and max_level > 1 then
		return (max - first) / (max_level - 1)
	end
	return if mod.Op == "Mul" then first - 1 else first
end

--- How much an upgrade helps a hive color, about the share of pollen it adds
const function UpgradeValue(
	upgrade: Types.RBCUpgrade,
	preset: string,
	level: number,
	zone_color: (string) -> string?
): number
	const max_level = upgrade.MaxStacks or 1
	local score = 0

	for _, mod in upgrade.BuffMods or {} do
		const weight = WEIGHTS[mod.Type]
		if not weight then
			continue
		end

		const params = mod.Params
		local part = weight

		if params then
			const color = params.Color or (if params.Tag and COLORS[params.Tag] then params.Tag else nil)
			if color then
				if normal_color(color) ~= preset then
					continue
				end
			elseif params.Zone then
				--a quest is only sometimes in one of these fields
				part *= if zone_color(params.Zone) == preset then 0.15 else 0.05
			elseif params.Tag then
				--bonuses for one source like bombs only help some hives
				part *= 0.25
			end
		end

		score += mod_gain(mod, level, max_level) * part
	end

	return score
end

const function cogs_gain(upgrade: Types.RBCUpgrade, level: number): number
	local gain = 0
	for _, mod in upgrade.BuffMods or {} do
		if mod.Type == "CogsPerRound" or mod.Type == "RBCMonetize" then
			gain += mod_gain(mod, level, upgrade.MaxStacks or 1)
		end
	end
	return gain
end

export type RBCUpgradeOptions = {
	read upgrades: { [string]: Types.RBCUpgrade? },
	--0 to 10, 0 = never, 1 = when it helps, more = always
	read priority: (string) -> number,
	read zone_color: (string) -> string?,
	read wanted: { [string]: boolean? },
}

--- The round this challenge most likely ends at
const function last_round(config: Types.StateConfig): number
	return if config.rbc_quit_at_round or config.rbc_disable_at_round
		then config.rbc_disable_at_round_min
		else LAST_ROUND
end

--- Returns the upgrade to buy, or the one to lock and save cogs for
const function ChooseUpgrade(
	options: { any },
	challenge: Types.RBCChallenge,
	cogs: number,
	config: Types.StateConfig,
	extra: RBCUpgradeOptions
): (number?, number?)
	const rounds_left = last_round(config) - challenge.Round + 1
	local best: number?
	local best_score = 0
	local lock: number?

	for i, option in options do
		--bought ones turn into "None"
		if type(option) ~= "table" then
			continue
		end

		const name, cost = option[1], option[2]
		const upgrade = extra.upgrades[name]
		if not upgrade or type(cost) ~= "number" then
			continue
		end

		const level = upgrade_level(challenge, name)
		if level >= (upgrade.MaxStacks or math.huge) then
			continue
		end

		const wanted = extra.wanted[name] == true
		if cost > cogs then
			if wanted then
				lock = lock or i
			end
			continue
		end

		const priority = if config.rbc_upgrades then extra.priority(name) else 1
		local score = 0

		if wanted then
			score = 100000
		elseif config.rbc_homepage and name == "Homepage" and level < config.rbc_homepage_min then
			score = 50000
		elseif priority >= 1 then
			const value = UpgradeValue(upgrade, config.rbc_preset, level, extra.zone_color)
			const cog_gain = cogs_gain(upgrade, level)

			--it has to pay for itself, without making the rest much worse
			if config.rbc_cog_upgrades and cog_gain * rounds_left >= cost and value > -0.1 then
				score = 500 + cog_gain * rounds_left - cost
			end

			if config.rbc_upgrades then
				const helps = value + cog_gain * 0.04
				score = math.max(score, math.min(helps / cost * 1000, 450))
				if priority >= 2 then
					score = priority * 1000 + math.max(score, 0)
				end
			end
		end

		if score > best_score then
			best = i
			best_score = score
		end
	end

	--keep the cogs for a wanted one, it costs about one round
	if lock and best_score < 100000 then
		return nil, lock
	end
	return best, nil
end

export type RBCFieldOptions = {
	read available: (string) -> boolean,
	--best field for a color
	read best: (string) -> string?,
	--field a monster is in
	read monster: (string) -> string?,
}

--- Only looks at unfinished tasks
const function ChooseField(
	quest: Types.RBCQuest,
	progress: { [number]: { number } },
	preset: string,
	options: RBCFieldOptions
): string?
	const function find(get: (Types.RBCQuestTask) -> string?): string?
		for i, task in quest.Tasks do
			const done = progress[i]
			if done and done[1] >= 1 then
				continue
			end

			const field = get(task)
			if field and options.available(field) then
				return field
			end
		end
		return nil
	end

	return find(function(task)
		return task.Zone
	end) or find(function(task)
		return if task.Color then options.best(normal_color(task.Color)) else nil
	end) or find(function(task)
		return if task.MonsterType then options.monster(task.MonsterType) else nil
	end) or options.best(preset)
end

const function QuestDone(quest: Types.RBCQuest, progress: { [number]: { number } }): boolean
	for i in quest.Tasks do
		const task = progress[i]
		if not task or task[1] < 1 then
			return false
		end
	end
	return #quest.Tasks > 0
end

--- Pollen to convert, honey to make, and if there's nothing else left to do
const function ConvertLeft(quest: Types.RBCQuest, progress: { [number]: { number } }): (number, number, boolean)
	local pollen = 0
	local honey = 0
	local only = true

	for i, task in quest.Tasks do
		const done = progress[i]
		const part = if done then done[1] else 0

		if part < 1 then
			const left = (task.Amount or 0) * (1 - part)
			if task.Type == "Convert Pollen" then
				pollen += left
			elseif task.Type == "Make Honey" then
				honey += left
			else
				only = false
			end
		end
	end
	return pollen, honey, only
end

const DRIVES: { [string]: { Tag: string, Item: string, Honey: number, Cogs: number } } = {
	Blue = { Tag = "RBBDrive", Item = "BlueDrive", Honey = 250000, Cogs = 50 },
	Red = { Tag = "RBRDrive", Item = "RedDrive", Honey = 250000, Cogs = 50 },
	White = { Tag = "RBWDrive", Item = "WhiteDrive", Honey = 250000, Cogs = 50 },
	Glitched = { Tag = "RBGDrive", Item = "GlitchedDrive", Honey = 1000000, Cogs = 100 },
}

const DRIVE_LIMIT = 5
const GLITCHED_ROUND = 15

--- Buys until there are `target` of them, for at most `max_honey`
const function CanBuyDrive(name: string, data: Types.ClientStatCache, max_honey: number, target: number): boolean
	const drive = DRIVES[name]
	const eggs = data.Eggs

	if not drive or (eggs[drive.Item] or 0) >= math.min(target, DRIVE_LIMIT) or (eggs.Cog or 0) < drive.Cogs then
		return false
	end

	const bundles = if data.Totals then data.Totals.Bundles else nil
	const count = (if bundles then bundles[drive.Tag] or 0 else 0) + 1
	if max_honey < drive.Honey * count * count then
		return false
	end

	if name == "Glitched" then
		--needs a gold cog amulet, and costs 5 of each
		const log = data.RoboChallenges
		return log ~= nil
			and (log.HighestRound or 0) >= GLITCHED_ROUND
			and (eggs.RedDrive or 0) >= 5
			and (eggs.WhiteDrive or 0) >= 5
			and (eggs.BlueDrive or 0) >= 5
	end
	return true
end

--- Seconds left from the text in the round's box, like "TIME:4:05" or "TIME:45s"
const function ParseTimer(text: string): number?
	const minutes, seconds = string.match(text, "(%d+):(%d+)%s*$")
	if minutes and seconds then
		return (tonumber(minutes) or 0) * 60 + (tonumber(seconds) or 0)
	end

	const only = string.match(text, "(%d+)s%s*$")
	return if only then tonumber(only) else nil
end

--- Turns the text of a quest option back into a task, for a menu that opened before the script started
const function ParseTask(text: string, fields: { string }): Types.RBCQuestTask?
	const task: Types.RBCQuestTask = { Type = "Collect Pollen" }

	if string.find(text, "Convert", 1, true) then
		task.Type = "Convert Pollen"
	elseif string.find(text, "Make", 1, true) and string.find(text, "Honey", 1, true) then
		task.Type = "Make Honey"
	elseif string.find(text, "Goo", 1, true) then
		task.Type = "Collect Goo"
	elseif string.find(text, "Token", 1, true) then
		task.Type = "Collect Tokens"
	elseif string.find(text, "Defeat", 1, true) then
		task.Type = "Defeat Monsters"
	elseif not string.find(text, "Pollen", 1, true) then
		return nil
	end

	for _, field in fields do
		if string.find(text, field, 1, true) then
			task.Zone = field
			return task
		end
	end

	for _, color in { "Blue", "Red", "White" } do
		if string.find(text, color, 1, true) then
			task.Color = color
			break
		end
	end
	return task
end

return {
	State = State,
	Reset = Reset,
	ClearMenu = ClearMenu,
	SetPhase = SetPhase,
	Answered = Answered,
	Recover = Recover,

	Active = Active,
	Running = Running,
	NextRound = NextRound,
	Completed = Completed,
	NormalColor = normal_color,

	TaskTags = TaskTags,
	ChooseQuest = ChooseQuest,
	ShouldRerollQuest = ShouldRerollQuest,
	RerollCost = RerollCost,
	ChooseBee = ChooseBee,
	UpgradeValue = UpgradeValue,
	ChooseUpgrade = ChooseUpgrade,
	ParseTimer = ParseTimer,
	ParseTask = ParseTask,
	ChooseField = ChooseField,
	QuestDone = QuestDone,
	ConvertLeft = ConvertLeft,
	CanBuyDrive = CanBuyDrive,
}
