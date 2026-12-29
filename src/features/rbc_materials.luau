const Types = require("@s/types")
const State = require("@s/state")
const Config = require("@s/core/config").Values

const Remotes = require("@s/remotes")
const Materials = require("@s/features/materials")

type RBCMaterial = {
	Name: string,
	EggType: string,
	ID: string,
	--seconds between two uses
	Interval: number,
	Drive: boolean?,
}

const CHECK_SECONDS = 1
const DEFAULT_ROUND = 10

const List: { RBCMaterial } = {}

--these only work in a round, and last until it ends
for _, color in { "Blue", "Red", "White", "Glitched" } do
	table.insert(List, {
		Name = color .. " Drive",
		EggType = color .. "Drive",
		ID = `rbc_materials_{string.lower(color)}drive`,
		Interval = 300,
		Drive = true,
	})
end

for _, material in Materials.List do
	const egg_type = Materials.EggType(material.Name)
	table.insert(List, {
		Name = material.Name,
		EggType = egg_type,
		ID = "rbc_materials_" .. string.lower(egg_type),
		Interval = material.DefaultInterval * (if material.Seconds then 1 else 60),
	})
end

const BUFFS: { [string]: string? } = {
	["Cloud Vial"] = "Cloud Boost",
	Snowflake = "Cool Breeze",
}

local next_check = 0

--- Uses the chosen materials of this round. `elapsed` is how long it runs already
const function Run(data: Types.ClientStatCache, round: number, elapsed: number)
	if os.clock() < next_check then
		return
	end
	next_check = os.clock() + CHECK_SECONDS

	const now = workspace:GetServerTimeNow()
	const times = data.PlayerActiveTimes

	for _, material in List do
		const min_round = Config[material.ID .. "_round"]
		if
			Config[material.ID] ~= true
			or round < (if type(min_round) == "number" then min_round else DEFAULT_ROUND)
			or (data.Eggs[material.EggType] or 0) <= 0
			or Remotes.GetBuffInfo(BUFFS[material.Name] or material.Name) ~= nil
		then
			continue
		end

		const last = times[material.Name]
		const since = if last then now - last else math.huge
		--one drive per round
		const ready = if material.Drive
			then since > math.min(elapsed, material.Interval)
			else since >= material.Interval

		if ready then
			const console = assert(State.Console)
			console.Log("Using material:", material.Name)
			Remotes.Event.PlayerActivesCommand({ Name = material.Name :: any })
			times[material.Name] = now
		end
	end
end

return {
	List = List,
	DefaultRound = DEFAULT_ROUND,
	Run = Run,
}
