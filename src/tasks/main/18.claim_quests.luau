const Types = require("@s/types")
const Manager = require("@s/core/manager")

const State = require("@s/state")
const Context = State.Context

const Config = require("@s/core/config")
const StateConfig = Config.State

const Services = require("@s/services")
const Player = Services.LocalPlayer
const WaitWhile = Services.WaitWhile

const Remotes = require("@s/remotes")
const Move = require("@s/movement").Move
const Menus = require("@s/tasks/main/2.menus")
const Dialog = Menus.Dialog

const Quests = require("@s/features/quests")
const QuestNpcs = require("@s/utils/constants/quest_npcs")

const CHECK_INTERVAL = 1
const RETRY_COOLDOWN = 60
const REOPEN_COOLDOWN = 5

local next_check = 0
const retry_at: { [string]: number? } = {}

const npc_reqs: { [string]: { Bees: number?, Gate: string? }? } = {
	["Panda Bear"] = { Bees = 5 },
	["Science Bear"] = { Bees = 10 },
	["Dapper Bear"] = { Bees = 10, Gate = "Dapper Shop" },
	["Polar Bear"] = { Bees = 15 },
	["Honey Bee"] = { Bees = 15 },
	["Riley Bee"] = { Bees = 15, Gate = "Red HQ" },
	["Bucko Bee"] = { Gate = "Blue HQ" },
	Onett = { Bees = 30 },
	["Spirit Bear"] = { Bees = 35 },
}

const function is_unlocked(name: string, data: Types.ClientStatCache): boolean
	const reqs = npc_reqs[name]
	if not reqs then
		return true
	end

	if reqs.Bees and State.Bees < reqs.Bees then
		return false
	end

	return not reqs.Gate or Remotes.IsGateOpen(reqs.Gate, data)
end

type ReadyQuest = {
	Phase: string,
	Title: string?,
	Xmas: boolean,
}

--- Event npcs can have a few versions ("Bee Bear 2025", "Bee Bear 2026"), only the ones in the map have a model
const function find_npcs(name: string): { Types.Npc }
	const found = {}
	for _, npc in Remotes.NPCData do
		const info = QuestNpcs.Find(npc.Name)
		if info and info.Name == name and npc.Model and npc.Model.Parent then
			table.insert(found, npc)
		end
	end
	return found
end

const function make_ready(phase: string, name: string): ReadyQuest
	const quest = Remotes.QuestData[name]
	const display_name = if quest then quest.DisplayName else nil

	return {
		Phase = phase,
		Title = if type(display_name) == "string" then display_name else name,
		Xmas = quest ~= nil and quest.Theme == "Xmas",
	}
end

--- Skips menus like "Give Present", the quest is behind them
const function get_ready_quest(npc: Types.Npc, data: Types.ClientStatCache): ReadyQuest?
	local override, override_phase = Remotes.ResolveOverrideEvent(npc.Name)
	if override and override.Type ~= "Single Quest" then
		override, override_phase = Remotes.ResolveOverrideEvent(npc.Name, override)
	end

	if override and override.Type == "Single Quest" and (override_phase == "Start" or override_phase == "Finish") then
		return make_ready(override_phase, override.Quest)
	end

	const index, phase = Remotes.GetNextEventPhase(npc.Name, data)
	const event = if index then npc.Events[index] else nil

	if event and (phase == "Start" or phase == "Finish") then
		if event.Type == "Single Quest" then
			return make_ready(phase, event.Quest)
		elseif event.Type == "Repeat Quest" then
			return { Phase = phase, Title = nil, Xmas = false }
		end
	end

	return nil
end

const function can_give_present(npc: Types.Npc, data: Types.ClientStatCache): boolean
	const override: any = Remotes.ResolveOverrideEvent(npc.Name)
	if not override or override.Type ~= "Options" or type(override.Options) ~= "table" then
		return false
	end

	for _, option in override.Options do
		const tag = option.ActionTag
		if type(tag) == "string" and string.sub(tag, 1, 11) == "GivePresent" then
			return Remotes.StatTools.CheckReqs(data, option.Requirements)
		end
	end
	return false
end

const function wants_presents(): boolean
	if not StateConfig.quest_enabled or not StateConfig.quest_presents then
		return false
	end

	Quests.Refresh()
	for _, quest in Quests.State.Priority do
		if quest.Type == "Present" then
			return true
		end
	end
	return false
end

const function open_dialog(name: string, npc: Types.Npc): boolean
	const model = npc.Model
	const platform = if model then model:FindFirstChild("Platform") else nil

	if not model or not platform or not platform:IsA("BasePart") then
		return false
	end

	if not Move(platform.Position, name) then
		return false
	end

	Remotes.Button("NPCs", nil, Player, model)
	WaitWhile(function()
		return not Context.Cancelled and not Dialog.Visible
	end, 4)

	if Context.Cancelled then
		return false
	end

	if not Dialog.Visible then
		const console = assert(State.Console)
		console.Error("Failed to open", name, "dialog")
		return false
	end

	return true
end

const function claim(name: string, npc: Types.Npc, quest: ReadyQuest): boolean
	const console = assert(State.Console)
	const action = if quest.Phase == "Start" then "Starting" else "Claiming"
	console.Status(nil, action, quest.Title or "quest", "from", name)

	if not open_dialog(name, npc) then
		return false
	end

	task.wait(0.2)
	return true
end

const function give_present(name: string, npc: Types.Npc): boolean
	const console = assert(State.Console)
	console.Status(nil, "Giving a present to", name)

	if not open_dialog(name, npc) then
		return false
	end

	Menus.GivePresent()
	task.wait(0.2)
	return true
end

Manager.Add("claim_quests", function(context)
	if os.clock() < next_check then
		return true
	end

	const data = Remotes.Cache()

	const presents = wants_presents()

	for _, info in QuestNpcs.List do
		const name = info.Name
		const normal = StateConfig.quest_claim[name]
		const xmas = StateConfig.quest_xmas_claim[name]

		if
			not normal and not xmas and not presents
			or os.clock() < (retry_at[name] or 0)
			or not is_unlocked(name, data)
		then
			continue
		end

		for _, npc in find_npcs(name) do
			local ok: boolean?

			if presents and can_give_present(npc, data) then
				ok = give_present(name, npc)
			else
				const quest = get_ready_quest(npc, data)
				if quest and (if quest.Xmas then xmas else normal) then
					ok = claim(name, npc, quest)
				end
			end

			if ok ~= nil then
				--also when it opened, so an npc that keeps the same state can't block everything
				if not Context.Cancelled then
					retry_at[name] = os.clock() + (if ok then REOPEN_COOLDOWN else RETRY_COOLDOWN)
				end

				-- menus task will handle it
				return false
			end
		end
	end

	next_check = os.clock() + CHECK_INTERVAL
	return true
end, nil, { "Passive" })

const function refresh()
	table.clear(retry_at)
	next_check = 0

	const enabled = next(StateConfig.quest_claim) ~= nil
		or next(StateConfig.quest_xmas_claim) ~= nil
		or StateConfig.quest_enabled and StateConfig.quest_presents
	Manager.Cancel("claim_quests", enabled, State.Task1, "Cancelled", true)
end

refresh()
Config.OnChange("quest_claim", refresh)
Config.OnChange("quest_xmas_claim", refresh)
Config.OnChange("quest_presents", refresh)
Config.Subscribe("quest_enabled", refresh)

return nil
