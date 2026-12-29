const StateConfig = require("@s/core/config").State
const Config = require("@s/core/config")
const Quests = require("@s/features/quests")

--- Active quest that needs this monster or, with `kind`, any quest of that type.
const function Find(monster: string?, kind: string?): any?
	if not StateConfig.quest_enabled then
		return nil
	end

	Quests.Refresh()
	for _, quest in Quests.State.Priority :: { any } do
		if kind then
			if quest.Type == kind then
				return quest
			end
		elseif quest.Type == "Mob" then
			if quest.MonsterType == monster then
				return quest
			end

			if type(quest.MonsterTypes) == "table" then
				for _, name in quest.MonsterTypes do
					if name == monster then
						return quest
					end
				end
			end
		end
	end
	return nil
end

--- True when a quest needs one of these monsters.
const function Wanted(...: string): boolean
	for _, name in { ... } do
		if Find(name) then
			return true
		end
	end
	return false
end

--- The main tasks stay enabled while quests could ask for them.
const function Possible(): boolean
	return StateConfig.quest_enabled and StateConfig.quest_mobs
end

const function OnToggle(fn: (any?) -> ())
	for _, id in { "quest_enabled", "quest_mobs" } do
		Config.Subscribe(id, fn)
	end
end

return {
	Find = Find,
	Wanted = Wanted,
	Possible = Possible,
	OnToggle = OnToggle,
}
