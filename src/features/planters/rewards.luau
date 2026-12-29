const Types = require("@s/types")
const State = require("@s/state")
const StateConfig = require("@s/core/config").State

const Core = require("@s/features/planters/rewards_core")
const Planters = require("@s/features/planters")
const Harvesting = require("@s/features/planters/harvest")
const Planting = require("@s/features/planters/plant")

const Rewards = require("@s/utils/constants/planters/monthly_rewards")
const Field = require("@s/movement/field")
const GetPlanters = require("@s/remotes").GetPlanters

const Services = require("@s/services")
const HttpService = Services.HttpService
const SAVE_PATH = `atlas/_planter_rewards_{Services.LocalPlayer.UserId}.json`

type Seen = {
	Name: string,
	Field: string,
	Growth: number,
	Pos: Vector3,
}

--has to be near it to harvest, planters can also disappear for other reasons
const HARVEST_RANGE = 60

const reward_state: Core.RewardState = { Timers = {}, History = {} }
local seen: { [number]: Seen } = {}

if isfile(SAVE_PATH) then
	const ok, content = pcall(function()
		return HttpService:JSONDecode(readfile(SAVE_PATH))
	end)

	if ok and type(content) == "table" then
		if type(content.Timers) == "table" then
			for id, collected in content.Timers do
				if type(id) == "string" and type(collected) == "number" then
					reward_state.Timers[id] = collected
				end
			end
		end

		if type(content.History) == "table" then
			for name, fields in content.History do
				if type(name) == "string" and type(fields) == "table" then
					const list = {}
					for _, field in fields do
						if type(field) == "string" then
							table.insert(list, field)
						end
					end
					reward_state.History[name] = list
				end
			end
		end
	end
end

const function save()
	const ok, err = pcall(function()
		writefile(SAVE_PATH, HttpService:JSONEncode(reward_state))
	end)

	if not ok then
		const console = assert(State.Console)
		console.Error("Failed to save planter rewards:", err)
	end
end

--- Watches the planters, so harvests by the player count too
const function Track()
	const now = {}
	for _, planter in GetPlanters() do
		const field = Field.Find(planter.Pos)
		if field then
			now[planter.ActorID] = {
				Name = Harvesting.GetName(planter),
				Field = field,
				Growth = planter.GrowthPercent,
				Pos = planter.Pos,
			}
		end
	end

	for id, planter in seen do
		if not now[id] and planter.Growth >= 1 and (planter.Pos - State.Root.Position).Magnitude < HARVEST_RANGE then
			const names = Core.Harvested(Rewards, reward_state, planter.Name, planter.Field, os.time())
			save()

			if #names > 0 then
				const console = assert(State.Console)
				console.Log(`Monthly reward: {table.concat(names, ", ")} ({planter.Name} in {planter.Field})`)
			end
		end
	end
	seen = now
end

const function is_selected(reward: Core.Reward): boolean
	if reward.Name == "Swirled Wax" then
		return StateConfig.planters_rewards_swirled and StateConfig.planters_rewards_swirled_p[reward.Planter] == true
	elseif reward.Name == "Caustic Wax" then
		return StateConfig.planters_rewards_caustic and StateConfig.planters_rewards_caustic_p[reward.Planter] == true
	end
	return StateConfig.planters_rewards_other[reward.Name] == true
end

const function get_wanted(): { Core.Reward }
	const selected = {}
	if StateConfig.planters_rewards_enabled then
		for _, reward in Rewards do
			if is_selected(reward) and Field.FieldNames[Core.NextField(reward, reward_state)] then
				table.insert(selected, reward)
			end
		end
	end
	return Core.Ready(selected, reward_state, os.time())
end

--- Planters that only give the reward when they are fully grown
const function IsForRewards(planter: Types.Planter): boolean
	const name = Harvesting.GetName(planter)
	const field = Field.Find(planter.Pos)

	for _, reward in get_wanted() do
		if reward.Planter == name and Core.NextField(reward, reward_state) == field then
			return true
		end
	end
	return false
end

--- Also takes planters from other fields if a reward needs them
const function Harvest(planters: { Types.Planter }): boolean
	const wanted: { [string]: boolean? } = {}
	for _, reward in get_wanted() do
		wanted[reward.Planter] = true
	end

	for _, planter in planters do
		if wanted[Harvesting.GetName(planter)] and planter.GrowthPercent >= 1 and Harvesting.Harvest(planter) then
			return true
		end
	end
	return false
end

const function Plant(): boolean
	for _, reward in get_wanted() do
		if not Planting.CanPlant() then
			break
		end

		const best_type, best_field = Planters.FindSpecific(reward.Planter, Core.NextField(reward, reward_state))

		if best_type and best_field and not Planting.Plant(best_type, best_field, reward.Name) then
			return false
		end
	end
	return true
end

const function GetTimers(): { { Reward: Core.Reward, Left: number, Step: number } }
	const list = {}
	for _, reward in Rewards do
		table.insert(list, {
			Reward = reward,
			Left = Core.TimeLeft(reward, reward_state, os.time()),
			Step = Core.Progress(reward, reward_state),
		})
	end
	return list
end

--- For rewards that were collected without atlas
const function SetCollected(id: string, collected: boolean)
	reward_state.Timers[id] = if collected then os.time() else nil
	save()
end

return {
	Track = Track,

	IsForRewards = IsForRewards,
	Harvest = Harvest,
	Plant = Plant,

	GetTimers = GetTimers,
	SetCollected = SetCollected,
}
