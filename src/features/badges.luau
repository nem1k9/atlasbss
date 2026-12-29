const State = require("@s/state")
const Tasks = require("@s/core/tasks")
const StateConfig = require("@s/core/config").State

const Remotes = require("@s/remotes")
const Core = require("@s/features/badges_core")
const FieldNames = require("@s/movement/field").FieldNames
const FieldAvailable = require("@s/features/field_available")

const Badges = require(require("@s/services").ReplicatedStorage.Badges) :: any

const REFRESH_SECONDS = 10
const CLAIM_SECONDS = 30
const RETRY_COOLDOWN = 600

type SetData = {
	NextTier: number?,
	CurrentAmount: number?,
	GoalAmount: number?,
	Collectible: boolean?,
}

local current: string?
local last_refresh = -math.huge

const retry_at: { [string]: number? } = {}

const function get_data(name: string): SetData?
	const ok, data = pcall(Badges.GetSetData, name, Remotes.Cache())
	return if ok and type(data) == "table" then data else nil
end

const function get_badges(): { Core.Badge }
	const list = {}

	for _, set in Badges.GetOrderedSets() do
		const field = set.Task.Zone
		if
			set.Task.Type ~= "Collect Pollen"
			or not field
			or not FieldNames[field]
			or StateConfig.badges_bl[field]
			or not FieldAvailable(field)
		then
			continue
		end

		const data = get_data(set.Name)
		if data and data.NextTier and data.GoalAmount and data.CurrentAmount and not data.Collectible then
			table.insert(list, {
				Field = field,
				Tier = data.NextTier,
				Left = data.GoalAmount - data.CurrentAmount,
			})
		end
	end
	return list
end

--- Field for the next badge, nil if it's disabled or everything is done
const function GetField(): string?
	if not StateConfig.badges then
		return nil
	end

	const now = os.clock()
	if now - last_refresh >= REFRESH_SECONDS or current and not FieldAvailable(current) then
		last_refresh = now
		current = Core.Pick(get_badges(), StateConfig.badges_prio, current)
	end
	return current
end

--- Picks again with the new settings
const function Reset()
	current = nil
	last_refresh = -math.huge
end

const function claim(set: { Name: string })
	const now = os.clock()
	if now < (retry_at[set.Name] or 0) then
		return
	end

	const data = get_data(set.Name)
	if not data or not data.Collectible then
		return
	end

	--the server answers with the new tier in the cache
	retry_at[set.Name] = now + RETRY_COOLDOWN
	Remotes.Event.BadgeEvent("Collect", set.Name)
	task.wait(2)

	const new = get_data(set.Name)
	const console = assert(State.Console)

	if new and new.NextTier ~= data.NextTier then
		retry_at[set.Name] = nil
		console.Log("Claimed", set.Name, "Badge")
	else
		console.Warn("Failed to claim", set.Name, "Badge")
	end
end

--- The badge menu works from everywhere, so this doesn't have to interrupt anything
const function ClaimToggle()
	if not StateConfig.badges_claim then
		Tasks.Cancel("badges_claim")
		return
	end

	Tasks.Add("badges_claim", function()
		--the config is loaded before the ui
		while not State.Console do
			task.wait(1)
		end

		while State.Active do
			for _, set in Badges.GetOrderedSets() do
				claim(set)
			end
			task.wait(CLAIM_SECONDS)
		end
	end)
end

return {
	GetField = GetField,
	Reset = Reset,
	ClaimToggle = ClaimToggle,
}
