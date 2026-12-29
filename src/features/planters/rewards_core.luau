--!strict
--timers and field order of monthly planter rewards, without roblox access

export type Reward = {
	read ID: string,
	read Planter: string,
	read Name: string,
	read Fields: { string },
	read Days: number,
}

export type RewardState = {
	--- When a reward was collected
	Timers: { [string]: number? },
	--- Last fields where a fully grown planter was harvested, for each planter
	History: { [string]: { string }? },
}

const DAY = 86400
const MAX_HISTORY = 4

const function TimeLeft(reward: Reward, state: RewardState, now: number): number
	const collected = state.Timers[reward.ID]
	return if collected then math.max(reward.Days * DAY - (now - collected), 0) else 0
end

--- How many of its fields were already done in the right order
const function Progress(reward: Reward, state: RewardState): number
	const history = state.History[reward.Planter]
	if not history then
		return 0
	end

	for count = math.min(#history, #reward.Fields - 1), 1, -1 do
		local matches = true
		for index = 1, count do
			if history[#history - count + index] ~= reward.Fields[index] then
				matches = false
				break
			end
		end

		if matches then
			return count
		end
	end
	return 0
end

const function NextField(reward: Reward, state: RewardState): string
	return reward.Fields[Progress(reward, state) + 1]
end

--- Call this after a fully grown planter was harvested. Returns the names of the collected rewards
const function Harvested(
	rewards: { readReward },
	state: RewardState,
	planter: string,
	field: string,
	now: number
): { string }
	const collected = {}

	for _, reward in rewards do
		if
			reward.Planter == planter
			and TimeLeft(reward, state, now) == 0
			and Progress(reward, state) == #reward.Fields - 1
			and NextField(reward, state) == field
		then
			table.insert(collected, reward)
		end
	end

	const history = state.History[planter] or {}
	state.History[planter] = history
	table.insert(history, field)
	if #history > MAX_HISTORY then
		table.remove(history, 1)
	end

	const names = {}
	for _, reward in collected do
		state.Timers[reward.ID] = now
		table.insert(names, reward.Name)

		--the next one starts from the first field again
		if #reward.Fields > 1 then
			table.clear(history)
		end
	end
	return names
end

--- Rewards that can be collected, the ones that are started already come first
const function Ready(rewards: { readReward }, state: RewardState, now: number): { Reward }
	const started, rest = {}, {}
	for _, reward in rewards do
		if TimeLeft(reward, state, now) == 0 then
			table.insert(if Progress(reward, state) > 0 then started else rest, reward)
		end
	end
	return table.move(rest, 1, #rest, #started + 1, started)
end

return {
	TimeLeft = TimeLeft,
	Progress = Progress,
	NextField = NextField,
	Harvested = Harvested,
	Ready = Ready,
}
