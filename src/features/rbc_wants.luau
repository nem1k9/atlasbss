-- What the active quests want from the Robo Bear Challenge. The quest code fills it, rbc prefers these choices.
-- It never starts a challenge, that still needs rbc_enabled.

export type RBCWanted = {
	--quest tags like "Make Honey" or "Collect Mountain Top Field Pollen"
	Quests: { [string]: boolean? },
	--upgrade names like "Autocomplete"
	Upgrades: { [string]: boolean? },
	--finish as many rounds (5 or higher) as possible
	Rounds: boolean?,
	--finish hive combos when choosing bees
	HiveCombos: boolean?,
	--kill golden cogmowers in every round
	GoldCog: boolean?,
}

type QuestTask = {
	read Type: string,
	read Tag: unknown?,
	read MonsterType: unknown?,
}

const Wanted: RBCWanted = {
	Quests = {},
	Upgrades = {},
}

const function Clear()
	table.clear(Wanted.Quests)
	table.clear(Wanted.Upgrades)
	Wanted.Rounds = nil
	Wanted.HiveCombos = nil
	Wanted.GoldCog = nil
end

--- Adds one unfinished quest task (as in Quests.Get(name).Tasks), returns false if it's not about rbc
const function Add(task: QuestTask): boolean
	const tag = task.Tag

	if task.Type == "Complete RBC Quests" and type(tag) == "string" then
		Wanted.Quests[tag] = true
		return true
	elseif task.Type == "Defeat Monsters" and task.MonsterType == "Golden Cogmower" then
		Wanted.GoldCog = true
		return true
	elseif task.Type ~= "Have Total" or type(tag) ~= "string" then
		return false
	end

	if string.find(tag, "^RBCRound%d+%+Completions$") then
		Wanted.Rounds = true
		return true
	elseif tag == "RBCHiveCombosActivated" then
		Wanted.HiveCombos = true
		return true
	end

	const upgrade = string.match(tag, "^RBC(.+)Purchased$")
	if upgrade then
		Wanted.Upgrades[upgrade] = true
		return true
	end
	return false
end

return {
	Wanted = Wanted,
	Clear = Clear,
	Add = Add,
}
