const Types = require("@s/types")
const StateConfig = require("@s/core/config").State
const State = require("@s/state")

const Core = require("@s/features/puffshrooms_core")
const Quests = require("@s/features/quests")
const Field = require("@s/movement/field")
const FieldAvailable = require("@s/features/field_available")
const GetBuffTile = require("@s/remotes").GetBuffTile
const Puffshrooms = require("@s/listeners/state").Items.Puffshroom

const MAX_BLESSING = 100
const BLESSING_REFRESH_AT = 600
const RUN_RESET_GAP = 120

const FIELD_PRESETS: { read [string]: (() -> { string })? } = {
	Blue = Field.ListBlue,
	Red = Field.ListRed,
	White = Field.ListWhite,
}

const ignored: { [Instance]: boolean? } = setmetatable({}, { __mode = "k" }) :: any

local breaks = 0
local last_break = 0

const function quests_enabled(): boolean
	return StateConfig.quest_enabled and StateConfig.quest_puffs
end

const function Enabled(): boolean
	return StateConfig.puffs_enabled or quests_enabled()
end

const function get_time_left(label: TextLabel?): number?
	-- stylua: ignore
	if not label or not label.Parent then return nil end

	const minutes, seconds = string.match(label.Text, "(%d+):(%d+)")
	if minutes and seconds then
		return (tonumber(minutes) or 0) * 60 + (tonumber(seconds) or 0)
	end
	return tonumber(string.match(label.Text, "(%d+)s"))
end

const function get_puff(data: Types.Puffshroom): Core.Puff
	const offset = data.Pos - State.Root.Position
	return {
		Field = data.Field,
		Rarity = data.Rarity,
		Level = data.Level,
		Distance = Vector3.new(offset.X, 0, offset.Z).Magnitude,
		TimeLeft = get_time_left(data.TimeLabel),
	}
end

const function get_quests(): { Core.Wanted }
	-- stylua: ignore
	if not quests_enabled() then return {} end

	Quests.Refresh()
	return Quests.State.Puffshrooms :: any
end

--- Whether the blessing needs more stacks, and whether it is missing or about to run out
const function get_blessing(): (boolean, boolean)
	if not StateConfig.puffs_enabled or not StateConfig.puffs_maintain then
		return false, false
	end

	const tile = GetBuffTile("Puffshroom Blessing")
	if not tile then
		return true, true
	end

	const left = tile.TimerStart + tile.TimerDur - workspace:GetServerTimeNow()
	return (tile.Combo or 1) < MAX_BLESSING, left < BLESSING_REFRESH_AT
end

const function get_settings(): Core.Settings
	if os.clock() - last_break > RUN_RESET_GAP then
		breaks = 0
	end

	const priority = table.clone(StateConfig.puffs_priority_fields)
	const preset = FIELD_PRESETS[StateConfig.puffs_field_prio]
	if preset then
		for _, field in preset() do
			priority[field] = true
		end
	end

	const needs_stacks, needs_any = get_blessing()
	const hunt_after = StateConfig.puffs_hunt_after

	return {
		Enabled = StateConfig.puffs_enabled,
		HighLevel = StateConfig.puffs_high_lvl_priority,
		NeedsStacks = needs_stacks,
		NeedsAny = needs_any,

		MinLevel = StateConfig.puffs_min_lvl,
		MaxLevel = StateConfig.puffs_max_lvl,
		MinTime = StateConfig.puffs_min_time,
		MinRarity = Core.RARITIES[StateConfig.puffs_min_rarity] or 1,

		HuntRarity = Core.RARITIES[StateConfig.puffs_hunt_rarity] or 3,
		HuntAny = hunt_after > 0 and breaks >= hunt_after,

		Blacklist = StateConfig.puffs_fields_bl,
		Priority = priority,
		CurrentField = Field.Find(State.Root.Position),
	}
end

const function can_reach(instance: Instance, data: Types.Puffshroom): boolean
	return instance.Parent ~= nil and not ignored[instance] and FieldAvailable(data.Field)
end

--- The quests that count this puffshroom
const function GetWanting(data: Types.Puffshroom): { any }
	const puff = get_puff(data)
	const wanting = {}
	for _, quest in get_quests() do
		if Core.IsWanted(puff, { quest }) then
			table.insert(wanting, quest)
		end
	end
	return wanting
end

--- Whether the settings or a quest allow it
const function IsAllowed(instance: Instance, data: Types.Puffshroom): boolean
	const puff = get_puff(data)
	return can_reach(instance, data) and Core.IsEligible(puff, Core.IsWanted(puff, get_quests()), get_settings())
end

const function Pick(): (Instance?, Types.Puffshroom?, number?)
	const puffs: { [Instance]: Core.Puff } = {}
	for instance, data in Puffshrooms do
		if can_reach(instance, data) then
			puffs[instance] = get_puff(data)
		end
	end

	const best, priority = Core.Pick(puffs, get_quests(), get_settings())
	if not best then
		return nil, nil, nil
	end
	return best, Puffshrooms[best], priority
end

const function Ignore(instance: Instance)
	ignored[instance] = true
end

const function AddBreak()
	breaks += 1
	last_break = os.clock()
end

return {
	Enabled = Enabled,
	GetWanting = GetWanting,
	IsAllowed = IsAllowed,
	Pick = Pick,
	Ignore = Ignore,
	AddBreak = AddBreak,
}
