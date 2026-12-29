--!strict
--picks a puffshroom, without roblox access

export type Puff = {
	read Field: string,
	read Rarity: number,
	read Level: number,
	read Distance: number,
	read TimeLeft: number?,
}

--- An entry without a value accepts anything
export type Wanted = {
	read Field: string?,
	read Rarity: string?,
	read Level: number?,
}

export type Settings = {
	read Enabled: boolean,
	read HighLevel: boolean,
	--- The blessing has less than 100 stacks, so more puffshrooms are better than good ones
	read NeedsStacks: boolean,
	--- The blessing is about to run out, rarity and minimum level don't matter anymore
	read NeedsAny: boolean,

	read MinLevel: number,
	read MaxLevel: number,
	read MinTime: number,
	read MinRarity: number,

	read HuntRarity: number,
	read HuntAny: boolean,

	read Blacklist: { [string]: boolean? },
	read Priority: { [string]: boolean? },
	read CurrentField: string?,
}

const RARITIES: { read [string]: number? } = {
	Common = 1,
	Rare = 2,
	Epic = 3,
	Legendary = 4,
	Mythic = 5,
}

const HUNT_PRIORITY = 4

--- The game also counts better rarities and higher levels for a quest
const function IsWanted(puff: Puff, quests: { Wanted }): boolean
	for _, quest in quests do
		if
			(not quest.Field or quest.Field == puff.Field)
			and (not quest.Rarity or puff.Rarity >= (RARITIES[quest.Rarity] or 1))
			and (not quest.Level or puff.Level >= quest.Level)
		then
			return true
		end
	end
	return false
end

const function IsEligible(puff: Puff, wanted: boolean, settings: Settings): boolean
	if puff.TimeLeft and puff.TimeLeft < settings.MinTime then
		return false
	elseif wanted then
		return true
	end

	return settings.Enabled
		and not settings.Blacklist[puff.Field]
		and puff.Level <= settings.MaxLevel
		and (settings.NeedsAny or puff.Level >= settings.MinLevel and puff.Rarity >= settings.MinRarity)
end

const function GetPriority(puff: Puff, wanted: boolean, settings: Settings): number
	if puff.Rarity >= settings.HuntRarity or settings.HuntAny and puff.Rarity >= 2 then
		return HUNT_PRIORITY + puff.Rarity
	end

	--staying in the same field only matters if levels don't
	const current = not settings.HighLevel and puff.Field == settings.CurrentField
	if wanted or settings.Priority[puff.Field] then
		return if current then 3 else 2
	end
	return if current then 1 else 0
end

--- Higher values are better, the first different one decides
const function get_rank(puff: Puff, priority: number, count: number, settings: Settings): { number }
	if settings.NeedsAny or settings.NeedsStacks then
		--low levels are popped faster
		return { if puff.Field == settings.CurrentField then 1 else 0, -puff.Level, -puff.Distance }
	elseif settings.HighLevel then
		return { priority, puff.Level, puff.Rarity, count, -puff.Distance }
	end
	return { priority, count, puff.Rarity, -puff.Distance }
end

const function is_better(rank: { number }, best: { number }): boolean
	for index, value in rank do
		if value ~= best[index] then
			return value > best[index]
		end
	end
	return false
end

--- Returns the key of the best puffshroom and its priority
const function Pick<K>(puffs: { [K]: Puff }, quests: { Wanted }, settings: Settings): (K?, number?)
	const counts: { [string]: number } = {}
	const eligible: { [K]: boolean } = {}

	for key, puff in puffs do
		const wanted = IsWanted(puff, quests)
		if IsEligible(puff, wanted, settings) then
			eligible[key] = wanted
			counts[puff.Field] = (counts[puff.Field] or 0) + 1
		end
	end

	local best: K?
	local best_rank: { number }?
	local best_priority: number?

	for key, wanted in eligible do
		const puff = puffs[key]
		const priority = GetPriority(puff, wanted, settings)
		const rank = get_rank(puff, priority, counts[puff.Field], settings)

		if not best_rank or is_better(rank, best_rank) then
			best, best_rank, best_priority = key, rank, priority
		end
	end

	return best, best_priority
end

return {
	RARITIES = RARITIES,
	HUNT_PRIORITY = HUNT_PRIORITY,

	IsWanted = IsWanted,
	IsEligible = IsEligible,
	Pick = Pick,
}
