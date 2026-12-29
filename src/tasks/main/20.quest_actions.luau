const Types = require("@s/types")
const Manager = require("@s/core/manager")
const QuestNote = require("@s/features/quest_note")
const Config = require("@s/core/config")
const StateConfig = Config.State

const State = require("@s/state")
const Remotes = require("@s/remotes")
const Quests = require("@s/features/quests")
const Core = require("@s/features/quest_actions/core")

type Action = {
	Type: string,
	Setting: string,
	--- Walks somewhere, so there is a break before the next one
	Moves: boolean?,
	--- Seconds until it can be done
	Wait: (Types.ActionQuest, Types.ClientStatCache) -> number,
	Run: (Types.ActionQuest, Types.ClientStatCache) -> Types.QuestActionResult,
}

const CHECK_SECONDS = 0.5
--waits are looked at again after this because items or settings can change
const RECHECK_SECONDS = 10
--farming between two actions that walk somewhere
const REST_SECONDS = 20

const function action(kind: string, setting: string, module: any): Action
	return { Type = kind, Setting = setting, Moves = module.Moves, Wait = module.Wait, Run = module.Run }
end

--most important first
const ACTIONS: { Action } = {
	action("Items", "quest_items", require("@s/features/quest_actions/items")),
	action("Toy", "quest_toys", require("@s/features/quest_actions/toy")),
	action("Match", "quest_memory_match", require("@s/features/quest_actions/match")),
	action("Share", "quest_share_beans", require("@s/features/quest_actions/share")),
	action("Donate", "quest_windshrine", require("@s/features/quest_actions/donate")),
	action("Craft", "quest_craft", require("@s/features/quest_actions/craft")),
	action("Feed", "quest_feed_bees", require("@s/features/quest_actions/feed")),
	action("RJ", "quest_rj", require("@s/features/quest_actions/rj")),
	action("Level", "quest_level_bees", require("@s/features/quest_actions/level")),
}

local next_check, next_move = 0, 0
const retry_at: { [string]: number? } = {}
const failures: { [string]: number? } = {}

const function failed(key: string, reason: string?)
	const times = (failures[key] or 0) + 1
	const seconds = Core.Backoff(times)
	failures[key] = times
	retry_at[key] = os.clock() + seconds

	const console = assert(State.Console)
	console.Warn(`Auto Quest: {key} failed, trying again in {seconds}s{if reason then `: {reason}` else ""}`, State.QuestNote or "")
end

--- An error would stop every task after this one, so it only counts as a failure
const function try<T>(key: string, fn: (Types.ActionQuest, Types.ClientStatCache) -> T, quest: Types.ActionQuest): T?
	const identity = getthreadidentity()
	const ok, result = pcall(fn, quest, Remotes.Cache())
	setthreadidentity(identity)

	if ok then
		return result
	end
	failed(key, tostring(result))
	return nil
end

Manager.Add("quest_actions", function()
	if os.clock() < next_check then
		return true
	end
	next_check = os.clock() + CHECK_SECONDS
	Quests.Refresh()

	for _, entry in ACTIONS do
		if not Config.Values[entry.Setting] or entry.Moves and os.clock() < next_move then
			continue
		end

		for _, item in Quests.State.Priority :: { any } do
			const quest: Types.ActionQuest = item
			if quest.Type ~= entry.Type then
				continue
			end

			const key = Core.Key(quest)
			if (retry_at[key] or 0) > os.clock() then
				continue
			end

			const wait_seconds = try(key, entry.Wait, quest)
			if not wait_seconds then
				continue
			elseif wait_seconds > 0 then
				retry_at[key] = os.clock() + math.min(wait_seconds, RECHECK_SECONDS)
				continue
			end

			QuestNote.Set({ quest })
			const result = try(key, entry.Run, quest)
			if result == "ok" then
				failures[key] = nil
			elseif result == "failed" or result == "cancelled" and State.Humanoid.Health <= 0 then
				failed(key)
			end
			State.QuestNote = nil

			if not entry.Moves then
				return true
			end

			next_move = os.clock() + REST_SECONDS
			return false
		end
	end

	return true
end, nil, { "Passive" })

const function refresh()
	next_check, next_move = 0, 0
	table.clear(retry_at)
	table.clear(failures)
	Manager.Cancel("quest_actions", StateConfig.quest_enabled, State.Task1, "Cancelled", true)
end

refresh()
--other quest tasks use OnChange for some of these
Config.Subscribe("quest_enabled", refresh)
Config.Subscribe("quest_treats", refresh)
Config.Subscribe("quest_rj_bee_bl", refresh)
for _, entry in ACTIONS do
	Config.Subscribe(entry.Setting, refresh)
end

return nil
