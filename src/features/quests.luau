const Types = require("@s/types")
const Config = require("@s/core/config")
const StateConfig = Config.State
const Values = Config.Values
const FieldNames = require("@s/movement/field").FieldNames
const Items = require("@s/listeners/state").Items
const QuestNpcs = require("@s/utils/constants/quest_npcs")
const QuestTasks = require("@s/features/quest_tasks")
const StickerSources = require("@s/features/sticker_sources")
const FieldAvailable = require("@s/features/field_available")

const SecureCall = require("@s/remotes/secure_call")
const ReplicatedStorage = require("@s/services").ReplicatedStorage

const Remotes = require("@s/remotes")
const Cache = Remotes.Cache

export type QuestData = {
	Title: string,
	Description: string,
	Theme: string?,

	Type: string,
	Progress: { number }?,
	Amount: number?,
	NPC: string?,
	Field: string?,
	Color: string?,
	Type2: string?,
	Tool: string?,
	MonsterType: string?,
	Toy: string?,
	Planter: string?,
	Item: string?,
	NectarType: string?,

	Any: boolean?,
	Level: number?,
	BeeType: string?,
	Rarity: string?,
	MonsterTypes: { string }?,
	Rune: string?,
	Sticker: string?,
	Rbc: { Kind: string, Name: string }?,
}

--- Tasks that are left for the "Check Quests" button
export type QuestReport = {
	Title: string,
	Xmas: boolean,
	Description: string,
	Progress: number,
	Status: "Doing" | "Disabled" | "Manual" | "Done",
	Reason: string?,
	NPC: string,
	--- How much is done of the amount, for tasks that count something
	Done: number?,
	Amount: number?,
}

export type StateQuests = {
	--- Every task that is being done
	All: { QuestData },
	List: { QuestData },
	Priority: { QuestData },
	Planters: { QuestData },
	Puffshrooms: { QuestData },

	Current: QuestData?,
	Tasks: {
		DupedTokens: boolean?,
		Petals: boolean?,
		Blooms: boolean?,
		Leaves: boolean?,
		Lobs: boolean?,
		Bubbles: boolean?,
		Flames: boolean?,
		Tokens: boolean?,
	},

	--- Things quests want that are only possible sometimes
	Wanted: {
		Fireflies: boolean?,
		Sprouts: boolean?,
		Windy: boolean?,
		StickBug: boolean?,
		--- Every sticker a quest wants and how many are missing in the sticker book
		Stickers: { [string]: number? },
		--- At least one of the stickers can be on a wall
		WallStickers: boolean?,
		--- Any wall sticker counts
		AnyWallSticker: boolean?,
		--- The hidden ones of the Sticker-Seeker quest
		SeekerStickers: boolean?,
		Runes: { [string]: boolean? },
		Tenacious: boolean?,
		--- The tasks as they are in the game, rbc_wants reads them
		Rbc: { any },
	},
}

const REFRESH_INTERVAL = 0.25
local last_refresh = 0
const warned: { [string]: boolean? } = {}

const StateQuests: StateQuests = {
	All = {},
	List = {},
	Priority = {},
	Planters = {},
	Puffshrooms = {},
	Tasks = {},
	Wanted = { Runes = {}, Rbc = {}, Stickers = {} },
}

const function is_xmas(quest_data: any): boolean
	return quest_data.Theme == "Xmas"
end

const function npc_enabled(npc_name: string, repeatable: boolean?, xmas: boolean): boolean
	--isn't an npc, the quest comes from the tool
	if npc_name == "Sticker-Seeker" then
		return StateConfig.quest_stickers
	end

	const npc = QuestNpcs.Find(npc_name)
	if not npc then
		return false
	end

	if xmas then
		return StateConfig.quest_xmas and Values[`quest_xmas_{npc.Key}`] == true
	elseif npc.Name == "Black Bear" then
		return if repeatable then StateConfig.quest_blackbear2 else StateConfig.quest_blackbear
	end

	return npc.Setting ~= nil and Values[npc.Setting] == true
end

const function toggle_enabled(action: QuestTasks.QuestAction): boolean
	const toggle = action.Toggle
	return not toggle or Values[toggle] == true
end

const function get_text(value: unknown, data: Types.ClientStatCache): string?
	local text = value
	if type(text) == "function" then
		text = SecureCall(text :: any, ReplicatedStorage.Gui.QuestMenu.QuestMenuData, data)
	end
	return if type(text) == "string" then text else nil
end

const function get_amount(task_info: any, data: Types.ClientStatCache): number?
	local amount = task_info.Amount
	if type(amount) == "function" then
		amount = SecureCall(amount, ReplicatedStorage.Quests, data)
	end
	return if type(amount) == "number" then amount else nil
end

const function is_current(quest: QuestData): boolean
	const current = StateQuests.Current
	return current ~= nil and quest.Title == current.Title and quest.Description == current.Description
end

const function get_score(quest: QuestData): number
	local score = 0

	if quest.Type == "Duped" then
		score += 20
	elseif quest.Type2 == "Field" then
		score += 2
	elseif quest.Type2 == "Color" then
		score += 1
	end

	if quest.Type == "Goo" then
		score += 5
	elseif quest.Any then
		--progresses while doing other quests too
		score -= 5
	end

	--takes long, so everything else first
	if quest.Sticker or quest.Type == "Bee Sticker" then
		score -= 20
	end

	if StateConfig.quest_bear_priority then
		const npc = QuestNpcs.Find(quest.NPC or "")
		if npc and StateConfig.quest_bear_priority_list[npc.Name] then
			score += 40
		end
	end

	if StateConfig.quest_xmas_prio and quest.Theme == "Xmas" then
		score += 10
	end

	return score
end

const function compare(a: QuestData, b: QuestData): boolean
	--finish the current quest first
	const current_a, current_b = is_current(a), is_current(b)
	if current_a ~= current_b then
		return current_a
	end

	const score_a, score_b = get_score(a), get_score(b)
	if score_a ~= score_b then
		return score_a > score_b
	end

	return (a.Amount or math.huge) < (b.Amount or math.huge)
end

const function add_action(quest: QuestData, action: QuestTasks.QuestAction, task_info: any, progress: { number })
	const list, priority = StateQuests.List, StateQuests.Priority
	const kind = action.Type
	const wanted = StateQuests.Wanted
	table.insert(StateQuests.All, quest)

	const sticker = action.Sticker
	if sticker then
		wanted.Stickers[sticker] = (wanted.Stickers[sticker] or 0) + (quest.Amount or 1)
	end

	if kind == "Wall Sticker" then
		wanted.WallStickers = true
	elseif kind == "Any Wall Sticker" then
		wanted.AnyWallSticker = true
	elseif kind == "Seeker Sticker" then
		wanted.SeekerStickers = true
	elseif kind == "Runes" then
		wanted.Runes[action.Rune or "Any"] = true
		wanted.Tenacious = wanted.Tenacious or action.Tenacious
	elseif kind == "Fireflies" then
		wanted.Fireflies = true
	elseif kind == "Sprout" then
		wanted.Sprouts = true
	elseif kind == "Stick Bug" then
		wanted.StickBug = true
	elseif kind == "RBC" then
		table.insert(wanted.Rbc, task_info)
	elseif kind == "Mob" and action.MonsterType == "Windy Bee" then
		wanted.Windy = true
	elseif kind == "Puffshrooms" then
		table.insert(StateQuests.Puffshrooms, quest)
	elseif kind == "Planter Tokens" then
		const field, count = string.gsub(task_info.Tag, "Planter In ", "")
		if FieldNames[field] then
			quest.Field = field
		elseif count == 0 then
			quest.Planter = task_info.Tag
		end

		if quest.Field or quest.Planter then
			table.insert(StateQuests.Planters, quest)
		end
	elseif kind == "Planter Items" then
		table.insert(StateQuests.Planters, quest)
	elseif kind == "Planter Nectar" then
		quest.NectarType = task_info.NectarType
		quest.Progress = progress
		table.insert(StateQuests.Planters, quest)
	elseif kind == "Tool" then
		const collector = Remotes.Collectors[action.Tool or ""]
		if collector and not collector.Restricted then
			table.insert(priority, quest)
		end
	elseif kind == "Duped" then
		const field = Items.CorruptedField
		if field then
			quest.Field = field
			table.insert(list, quest)
		end
	elseif action.Any or action.Field or action.Color then
		--locked fields
		if action.Field and FieldNames[action.Field] == nil then
			return
		end

		quest.Type2 = if action.Field then "Field" elseif action.Color then "Color" else nil
		table.insert(list, quest)
	else
		table.insert(priority, quest)
	end
end

--- Same rule as the quest menu. Quests of old events stay in the data forever
const function is_displayable(quest_data: any): boolean
	const expiration = quest_data.Expiration
	return not quest_data.Hidden and (not expiration or workspace:GetServerTimeNow() < expiration)
end

--- Calls `callback` for every task that is not done yet
const function for_each_task(
	data: Types.ClientStatCache,
	filter: ((quest_data: any) -> boolean)?,
	callback: (
		quest_data: any,
		task_info: any,
		progress: { number },
		title: string,
		description: string
	) -> (),
	with_done: boolean?
)
	for _, active in data.Quests.Active do
		const quest_data = Remotes.QuestData[active.Name] :: any
		if not quest_data or not quest_data.NPC or not is_displayable(quest_data) or filter and not filter(quest_data) then
			continue
		end

		--one broken quest should not stop the other ones
		const ok, err = pcall(function()
			local tasks = quest_data.Tasks
			const progress = Remotes.QuestProgress(tasks, data, active.StartValues, quest_data.Name)

			if type(tasks) == "function" then
				tasks = SecureCall(tasks, ReplicatedStorage.Quests, data)
			end

			const title = get_text(quest_data.DisplayName, data) or quest_data.Name
			for i, task_progress in progress do
				const task_info = tasks[i]
				if (with_done or task_progress[1] < 1) and task_info then
					callback(
						quest_data,
						task_info,
						task_progress,
						title,
						get_text(task_info.Description, data) or task_info.Type
					)
				end
			end
		end)

		if not ok and not warned[active.Name] then
			warned[active.Name] = true
			warn(`Failed to read quest {active.Name}: {err}`)
		end
	end
end

const function is_field(name: string): boolean
	return FieldNames[name] ~= nil and FieldAvailable(name)
end

--- If the hive has a bee that can find the sticker
const function has_bee(need: StickerSources.BeeNeed): boolean
	const wanted_type = if need.Name then string.gsub(need.Name, " ", "") else nil
	for _, column in (Cache() :: any).Honeycomb do
		for _, bee in column do
			if
				type(bee) == "table"
				and (wanted_type == nil or bee.Type == wanted_type)
				and (not need.Gifted or bee.Traits and table.find(bee.Traits, "Gifted"))
				and (not need.Mutated or bee.Mutas and next(bee.Mutas) ~= nil)
			then
				return true
			end
		end
	end
	return false
end

const function resolve(
	task_info: any,
	description: string,
	data: Types.ClientStatCache
): (QuestTasks.QuestAction?, string?)
	local sticker
	if task_info.Type == "Obtain To Give" then
		const pack = Remotes.GetGivePack(task_info, data)
		if pack and pack.Category == "Sticker" and pack.Type then
			sticker = (Remotes.StickerTypes :: any)[pack.Type]
		end
	end
	return QuestTasks.Resolve(task_info, description, sticker, is_field, has_bee)
end

--- Stickers of every active quest, also the disabled and finished ones. These should never be discarded.
--- `skip_expired` leaves out the ones of old events, they can't be finished anymore
const function QuestStickers(skip_expired: boolean?): { [string]: boolean? }
	const names: { [string]: boolean? } = {}
	const data = Cache()

	for _, active in data.Quests.Active do
		const quest_data = Remotes.QuestData[active.Name] :: any
		const expiration = if quest_data then quest_data.Expiration else nil
		if skip_expired and expiration and workspace:GetServerTimeNow() >= expiration then
			continue
		end

		local tasks = if quest_data then quest_data.Tasks else nil
		if type(tasks) == "function" then
			const ok, result = pcall(SecureCall, tasks, ReplicatedStorage.Quests, data)
			tasks = if ok then result else nil
		end

		if type(tasks) ~= "table" then
			continue
		end

		for _, task_info in tasks do
			const pack = task_info.Pack or task_info.Item
			if task_info.Type == "Obtain To Give" and type(pack) == "table" and pack.Category == "Sticker" then
				for _, name in if type(pack.Type) == "table" then pack.Type else { pack.Type } do
					names[name] = true
				end
			end
		end
	end

	return names
end

const function Refresh()
	if os.clock() - last_refresh < REFRESH_INTERVAL then
		return
	end

	const wanted = StateQuests.Wanted
	const planters = StateQuests.Planters

	table.clear(StateQuests.All)
	table.clear(StateQuests.List)
	table.clear(StateQuests.Priority)
	table.clear(StateQuests.Puffshrooms)
	table.clear(planters)

	table.clear(wanted.Runes)
	table.clear(wanted.Rbc)
	wanted.Fireflies = nil
	wanted.Sprouts = nil
	wanted.Windy = nil
	wanted.StickBug = nil
	wanted.Tenacious = nil
	table.clear(wanted.Stickers)
	wanted.WallStickers = nil
	wanted.AnyWallSticker = nil
	wanted.SeekerStickers = nil

	last_refresh = os.clock()
	if not StateConfig.quest_enabled then
		return
	end

	const data = Cache()

	for_each_task(data, function(quest_data)
		return npc_enabled(quest_data.NPC, quest_data.Repeatable, is_xmas(quest_data))
	end, function(quest_data, task_info, progress, title, description)
		const action = resolve(task_info, description, data)
		if not action or not toggle_enabled(action) then
			return
		end

		const amount = if action.Sticker
			then assert(Remotes.GetGivePack(task_info, data)).Amount
			else get_amount(task_info, data)
		add_action({
			Type = action.Type,
			Title = title,
			Description = description,
			Theme = quest_data.Theme,
			NPC = quest_data.NPC,

			Progress = progress,
			Amount = if amount then math.max(amount - (progress[2] or 0), 0) else nil,

			Any = action.Any,
			Field = action.Field,
			Color = action.Color,

			Item = action.Item,
			Toy = action.Toy,
			Tool = action.Tool,
			Level = action.Level,
			BeeType = action.BeeType,
			Rarity = action.Rarity,
			MonsterType = action.MonsterType,
			MonsterTypes = action.MonsterTypes,
			Rune = action.Rune,
			Sticker = action.Sticker,
			Rbc = action.Rbc,
		}, action, task_info, progress)
	end)

	table.sort(StateQuests.List, compare)

	--nectar last
	table.sort(planters, function(a, b)
		return a.Type ~= "Planter Nectar" and b.Type == "Planter Nectar"
	end)
end

--- Every unfinished task and if Atlas is able to do it, `with_done` has the finished ones too
const function Report(with_done: boolean?): { QuestReport }
	const reports: { QuestReport } = {}
	const data = Cache()

	for_each_task(data, nil, function(quest_data, task_info, progress, title, description)
		const xmas = is_xmas(quest_data)
		const done = progress[1] >= 1
		local action, reason
		if not done then
			action, reason = resolve(task_info, description, data)
		end

		local status: "Doing" | "Disabled" | "Manual" | "Done" = if done then "Done" else "Manual"
		local why = reason

		if action then
			status = "Disabled"
			if not StateConfig.quest_enabled then
				why = "Auto Complete Quests is disabled"
			elseif not npc_enabled(quest_data.NPC, quest_data.Repeatable, xmas) then
				why = `{quest_data.NPC} is disabled`
			elseif not toggle_enabled(action) then
				why = `the setting for "{action.Type}" is disabled`
			else
				status = "Doing"
				why = nil
			end
		end

		table.insert(reports, {
			Title = title,
			Xmas = xmas,
			Description = description,
			Progress = progress[1],
			Status = status,
			Reason = why,
			NPC = quest_data.NPC,
			Done = progress[2],
			Amount = get_amount(task_info, data),
		})
	end, with_done)

	return reports
end

const function Reset()
	last_refresh = 0
	StateQuests.Current = nil
	table.clear(StateQuests.Tasks)
end

return {
	State = StateQuests,
	Refresh = Refresh,
	Report = Report,
	QuestStickers = QuestStickers,
	Reset = Reset,
}
