const Types = require("@s/types")
const Manager = require("@s/core/manager")
const QuestNote = require("@s/features/quest_note")
const State = require("@s/state")

const Config = require("@s/core/config")
const StateConfig = Config.State

const Quests = require("@s/features/quests")
const StateQuests = Quests.State
const QuestTasks = StateQuests.Tasks

const Field = require("@s/movement/field")
const FieldNames = Field.FieldNames
const WindyMobs = require("@s/listeners/state").Items.WindyMob

const FieldAvailable = require("@s/features/field_available")
const FindWinds = require("@s/features/winds")
const PetalFields = require("@s/utils/constants/petal_fields")
const QuestNpcs = require("@s/utils/constants/quest_npcs")

const field_fallbacks: { [string]: { string }? } = {
	["Stump Field"] = { "Pine Tree Forest", "Bamboo Field" },
	["Coconut Field"] = { "Spider Field" },
}

const function find_available(list: { string }?): string?
	if list then
		for _, field in list do
			if FieldAvailable(field) then
				return field
			end
		end
	end

	return nil
end

const function get_best_field(color: string): string?
	local field: string
	local list: { string }

	if color == "Blue" then
		field, list = StateConfig.quest_best_blue_field, Field.ListBlue()
	elseif color == "Red" then
		field, list = StateConfig.quest_best_red_field, Field.ListRed()
	elseif color == "White" then
		field, list = StateConfig.quest_best_white_field, Field.ListWhite()
	else
		return nil
	end

	if not FieldNames[field] then
		field = list[#list]
	end

	if not field then
		return nil
	end

	return if FieldAvailable(field) then field else find_available(field_fallbacks[field])
end

const function get_quest_field(quest: Types.QuestData): string?
	const field = quest.Field
	if field then
		return if FieldAvailable(field) then field else nil
	end

	const color = quest.Color
	if not color then
		const selected = StateConfig.field
		return if quest.Any and FieldAvailable(selected) then selected else nil
	end

	if quest.Type ~= "Petals" then
		return get_best_field(color)
	end

	return if color == "Any" then StateConfig.field else find_available(PetalFields[color])
end

const TARGET_NAMES: { [string]: string? } = {
	Tokens = "tokens",
	Rage = "rage tokens",
	Leaves = "leaves",
	Lobs = "lobs",
	Bubbles = "bubbles",
	Flames = "flames",
	["Bee Sticker"] = "stickers from bees",
}

const function get_target(quest: Types.QuestData): string
	if quest.Type == "Duped" then
		return "duped tokens"
	elseif quest.Type == "Goo" then
		return "goo"
	elseif TARGET_NAMES[quest.Type] then
		return TARGET_NAMES[quest.Type] :: string
	end

	const name = if quest.Type == "Petals" then "petals" else "pollen"
	return if quest.Color then `{string.lower(quest.Color)} {name}` else name
end

const Happenings = require("@s/features/happenings")
const RbcWants = require("@s/features/rbc_wants")
const FlowersToggle = require("@s/listeners/events/flowers")
const SproutsToggle = require("@s/listeners/events/sprouts")
local had_leaves: boolean?
local had_sprouts: boolean?

--these listeners are only connected when something needs them
const function update_listeners()
	if had_leaves ~= QuestTasks.Leaves then
		had_leaves = QuestTasks.Leaves
		FlowersToggle()
	end

	const sprouts = StateQuests.Wanted.Sprouts
	if had_sprouts ~= sprouts then
		had_sprouts = sprouts
		SproutsToggle()
	end

	const runes = StateQuests.Wanted.Runes
	const any_rune = runes.Any
	Happenings.SetWanted(StateQuests.Wanted.Fireflies, {
		["Sunflower Beams"] = any_rune or runes["Sunflower Beams"],
		Bramble = any_rune or runes.Bramble,
		["Bamboo Shoots"] = any_rune or runes["Bamboo Shoots"],
	})
	Happenings.Wanted.Tenacious = StateQuests.Wanted.Tenacious

	RbcWants.Clear()
	for _, task_info in StateQuests.Wanted.Rbc do
		RbcWants.Add(task_info)
	end

	if StateQuests.Wanted.StickBug then
		Manager.EnabledTasks.stickbug = true
	end

	if StateQuests.Wanted.Windy and next(WindyMobs) then
		Manager.EnabledTasks.windy = true
	end
end

Manager.Add("quests", function(context)
	Quests.Refresh()
	table.clear(QuestTasks)

	if StateConfig.winds_farm and StateConfig.winds_ignore_quests and FindWinds() then
		StateQuests.Current = nil
		return true
	end

	for _, quest in StateQuests.List do
		const field = get_quest_field(quest)
		if not field then
			continue
		end

		if field ~= State.FieldName then
			Field.Set(field, true, true)
		end

		if quest.Type == "Duped" then
			QuestTasks.DupedTokens = true
		elseif quest.Type == "Petals" then
			QuestTasks.Petals = true
			QuestTasks.Blooms = StateConfig.quest_near_blooms or nil
		elseif quest.Type == "Goo" and StateConfig.quest_goo_method == "Gumdrops" then
			context.Gumdrops = true
			Manager.EnabledTasks.materials = true
		elseif quest.Type == "Tokens" or quest.Type == "Rage" then
			--also collects honey and treat tokens
			context.Loot2 = true
			QuestTasks.Tokens = true
		elseif quest.Type == "Leaves" then
			QuestTasks.Leaves = true
		elseif quest.Type == "Lobs" then
			QuestTasks.Lobs = true
		elseif quest.Type == "Bubbles" then
			QuestTasks.Bubbles = true
		elseif quest.Type == "Flames" then
			QuestTasks.Flames = true
		end
		update_listeners()

		StateQuests.Current = quest
		const console = assert(State.Console)
		QuestNote.Set({ quest })
		console.Status(true, `Auto Quest: Collecting {get_target(quest)} in {field}`)
		return "farm"
	end

	StateQuests.Current = nil
	update_listeners()
	return true
end)

Config.OnChange("quest_ants", FlowersToggle)
FlowersToggle()

const BloomsToggle = require("@s/listeners/functions/blooms")
Config.OnChange("quest_near_blooms", BloomsToggle)
BloomsToggle()

const function refresh()
	Quests.Reset()
	Quests.Refresh()
	update_listeners()
	Manager.Cancel("quests", StateConfig.quest_enabled, State.Task1, "Cancelled", true)
end

const settings = {
	"quest_enabled",
	"quest_best_blue_field",
	"quest_best_red_field",
	"quest_best_white_field",
	"quest_goo_method",
	"quest_xmas",
	"quest_xmas_prio",
	"quest_bear_priority",
	"quest_bear_priority_list",
	"quest_pollen",
	"quest_goo",
	"quest_petals",
	"quest_tokens",
	"quest_lobs",
	"quest_flames",
	"quest_sprouts",
	"quest_mobs",
	"quest_runes",
	"quest_stickbug_challenge",
	"quest_stickers",
	"quest_stickers_bees",
	"quest_fireflies",
	"quest_rage_tokens",
}
for _, npc in QuestNpcs.List do
	table.insert(settings, `quest_xmas_{npc.Key}`)
	if npc.Setting then
		table.insert(settings, npc.Setting)
	end
end
for _, name in settings do
	Config.Subscribe(name, refresh)
end

refresh()
return nil
