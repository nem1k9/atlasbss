--Shows in the console which quest a task is for and who gave it

const State = require("@s/state")
const Quests = require("@s/features/quests")
const QuestNpcs = require("@s/utils/constants/quest_npcs")

type Quest = {
	read Type: string,
	read Title: string?,
	read NPC: string?,
	read MonsterType: string?,
	read MonsterTypes: { string }?,
	read Rune: string?,
	read Sticker: string?,
}

const function describe(quest: Quest): string
	--the same npc has names like "Bee Bear 4" for its other quests
	const npc = QuestNpcs.Find(quest.NPC or "")
	const name = if npc then npc.Name else quest.NPC or "?"
	const title = quest.Title or "?"

	--some titles already start with the npc
	return if string.sub(title, 1, #name + 1) == `{name}:` then title else `{name}: {title}`
end

--- The console adds this to the status until the next task starts
const function Set(quests: { any })
	const names: { string } = {}
	for _, quest in quests do
		const name = describe(quest)
		if not table.find(names, name) then
			table.insert(names, name)
		end
	end

	const count = #names
	State.QuestNote = if count == 0
		then nil
		elseif count == 1 then `({names[1]})`
		else `({names[1]} +{count - 1} more)`
end

const function is_about(quest: Quest, names: { string }): boolean
	const name = quest.MonsterType or quest.Rune or quest.Sticker
	if name and table.find(names, name) then
		return true
	end

	for _, monster in quest.MonsterTypes or {} do
		if table.find(names, monster) then
			return true
		end
	end
	return name == nil and quest.MonsterTypes == nil
end

--- `kinds`: types of the quest tasks, `names`: monsters, runes or stickers. A task that takes any of them always counts
const function Find(kinds: { string }, names: { string }?)
	Quests.Refresh()

	const found: { Quest } = {}
	for _, quest in Quests.State.All :: { any } do
		if table.find(kinds, quest.Type) and (names == nil or is_about(quest, names)) then
			table.insert(found, quest)
		end
	end
	Set(found)
end

return {
	Set = Set,
	Find = Find,
}
