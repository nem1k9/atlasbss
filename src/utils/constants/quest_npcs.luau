export type QuestNpc = {
	read Name: string,
	read Key: string,
	--- Setting for its normal quests. Black Bear is handled separately, its repeatable quests have their own setting
	read Setting: string?,
}

const list: { QuestNpc } = {
	{ Name = "Bee Bear", Key = "beebear" },
	{ Name = "Black Bear", Key = "blackbear" },
	{ Name = "Brown Bear", Key = "brownbear", Setting = "quest_brownbear" },
	{ Name = "Bucko Bee", Key = "buckobee", Setting = "quest_buckobee" },
	{ Name = "Dapper Bear", Key = "dapperbear", Setting = "quest_dapperbear" },
	{ Name = "Gummy Bear", Key = "gummybear", Setting = "quest_gummybear" },
	{ Name = "Honey Bee", Key = "honeybee", Setting = "quest_honeybee" },
	{ Name = "Mother Bear", Key = "motherbear", Setting = "quest_motherbear" },
	{ Name = "Onett", Key = "onett", Setting = "quest_onett" },
	{ Name = "Panda Bear", Key = "pandabear", Setting = "quest_pandabear" },
	{ Name = "Polar Bear", Key = "polarbear", Setting = "quest_polarbear" },
	{ Name = "Riley Bee", Key = "rileybee", Setting = "quest_rileybee" },
	{ Name = "Robo Bear", Key = "robobear", Setting = "quest_robobear" },
	{ Name = "Science Bear", Key = "sciencebear", Setting = "quest_sciencebear" },
	{ Name = "Spirit Bear", Key = "spiritbear", Setting = "quest_spiritbear" },
	{ Name = "Stick Bug", Key = "stickbug", Setting = "quest_stickbug" },
	{ Name = "Sun Bear", Key = "sunbear", Setting = "quest_sunbear" },
}

const names: { string } = {}
for i, npc in list do
	names[i] = npc.Name
end

--- Event npcs have a number or year after their name: "Bee Bear 2026", "Gummy Bear 2"
const function Find(npc_name: string): QuestNpc?
	const name = string.gsub(npc_name, "%s+%d+$", "")
	for _, npc in list do
		if npc.Name == name then
			return npc
		end
	end
	return nil
end

return {
	List = list,
	Names = names,
	Find = Find,
}
