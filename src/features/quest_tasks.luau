--[[
	Turns a task of a quest into something Atlas can do. No game access here so it can be tested.
	Returns nil and a reason if it can't be done automatically.
]]

const StickerSources = require("@s/features/sticker_sources")

export type QuestAction = {
	Type: string,
	--- Setting that has to be enabled
	Toggle: string?,

	Field: string?,
	Color: string?,
	--- Any field works, the selected field is used
	Any: boolean?,

	Item: string?,
	Toy: string?,
	Tool: string?,
	Level: number?,
	BeeType: string?,
	Rarity: string?,
	MonsterType: string?,
	MonsterTypes: { string }?,
	--- Which rune anomaly
	Rune: string?,
	--- Only Tenacious Brambles count
	Tenacious: boolean?,
	--- The sticker that has to be given to the npc
	Sticker: string?,
	--- What to pick in the robo bear challenge
	Rbc: { Kind: string, Name: string }?,
}

--tokens and items that come from flowers of a color or from one field
const TOKEN_COLORS: { [string]: string? } = {
	["Blue Ability"] = "Blue",
	["Red Ability"] = "Red",
	["Blue Boost"] = "Blue",
	["Red Boost"] = "Red",
	["Red Bomb"] = "Red",
	["Blue Bomb"] = "Blue",
	Rage = "Red",
	Blueberry = "Blue",
	Strawberry = "Red",
}

const TOKEN_FIELDS: { [string]: string? } = {
	["Sunflower Seed"] = "Sunflower Field",
	SunflowerSeed = "Sunflower Field",
	Pineapple = "Pineapple Patch",
}

--these appear in every field while farming
const ANY_TOKENS: { [string]: boolean? } = {
	Ability = true,
	["Baby Love"] = true,
	Battle = true,
	Bomb = true,
	Boost = true,
	["Cub Buddy"] = true,
	["Event Bee Ability"] = true,
	["Festive Gift"] = true,
	Focus = true,
	["Gummy Ability"] = true,
	Haste = true,
	Honey = true,
	["Honey Gift"] = true,
	Inspire = true,
	Mark = true,
	Melody = true,
	["Token Link"] = true,

	Gumdrops = true,
	["Jelly Beans"] = true,
	["Red Jelly Bean"] = true,
	["Blue Jelly Bean"] = true,
	["Royal Jelly"] = true,
	Snowflake = true,
	Ticket = true,
	Treat = true,
}

const ANY_ITEMS: { [string]: boolean? } = {
	Bitterberry = true,
	Gumdrops = true,
	JellyBeans = true,
	Neonberry = true,
	RoyalJelly = true,
	Snowflake = true,
	Ticket = true,
	Treat = true,
}

const TREATS: { [string]: boolean? } = {
	Treat = true,
	Blueberry = true,
	Strawberry = true,
	SunflowerSeed = true,
	Pineapple = true,
	Bitterberry = true,
	Neonberry = true,
	MoonCharm = true,
	GingerbreadBear = true,
}

const MONSTERS: { [string]: boolean? } = {
	["Coconut Crab"] = true,
	["King Beetle"] = true,
	Ladybug = true,
	Mantis = true,
	["Mondo Chick"] = true,
	["Rhino Beetle"] = true,
	Scorpion = true,
	Spider = true,
	["Stump Snail"] = true,
	["Tunnel Bear"] = true,
	["Vicious Bee"] = true,
	Werewolf = true,
	["Windy Bee"] = true,
}

const TOKEN_TOYS: { [string]: string? } = {
	["Beesmas Feast"] = "Beesmas Feast",
	Honeystorm = "Honeystorm",
	Stocking = "Stockings",
	["Honey Wreath"] = "Honey Wreath",
}

const ITEM_TOYS: { [string]: string? } = {
	GingerbreadBear = "Gingerbread House",
	Glue = "Glue Dispenser",
}

const RUNE_STATS: { [string]: string } = {
	BambooShootsGrown = "Bamboo Shoots",
	SunflowerBeamsLevelUps = "Sunflower Beams",
	SunflowerBeamsReachedLevel = "Sunflower Beams",
	BramblesDefeated = "Bramble",
	TenaciousBramblesDefeated = "Bramble",
	RosebudReachedLevel = "Bramble",
	Activated = "Any",
}

const RBC_ONLY: { [string]: boolean? } = {
	Cogmower = true,
	["Golden Cogmower"] = true,
	Cogturret = true,
	Mechsquito = true,
	["Mega Mechsquito"] = true,
}

const function rbc(kind: string, name: string): QuestAction
	return { Type = "RBC", Toggle = "quest_rbc", Rbc = { Kind = kind, Name = name } }
end

const function mob(task_info: any, name: string): QuestAction
	return {
		Type = "Mob",
		Toggle = "quest_mobs",
		MonsterType = name,
		MonsterTypes = task_info.MonsterTypes,
	}
end

const function pollen(task_info: any, kind: string, toggle: string): QuestAction
	if task_info.Zone == "Ant Field" then
		return { Type = "Ant", Toggle = "quest_ants" }
	elseif task_info.Challenge then
		return { Type = "Ant", Toggle = "quest_ants" }
	elseif task_info.Tag then
		return { Type = "Tool", Toggle = "quest_tools", Tool = task_info.Tag }
	end

	const zone, color = task_info.Zone, task_info.Color
	return {
		Type = kind,
		Toggle = toggle,
		Field = zone,
		Color = if zone then nil else color,
		Any = if zone or color then nil else true,
	}
end

const function token(task_info: any, tag: string): (QuestAction?, string?)
	if tag == "Duped Ability" then
		return { Type = "Duped", Toggle = "quest_duped_tokens" }
	elseif string.find(tag, "Planter", 1, true) then
		return { Type = "Planter Tokens", Toggle = "quest_planters" }
	elseif tag == "Snowbear" then
		return { Type = "Snowbear", Toggle = "quest_snowbear" }
	elseif tag == "Leaves" then
		return { Type = "Leaves", Toggle = "quest_tokens", Any = true }
	elseif tag == "Sprout" then
		return { Type = "Sprout", Toggle = "quest_sprouts" }
	elseif tag == "Fireflies" or tag == "Sparkles" or tag == "Moon Charm" then
		return { Type = "Fireflies", Toggle = "quest_fireflies" }
	elseif string.find(tag, "Lob", 1, true) then
		return { Type = "Lobs", Toggle = "quest_lobs", Any = true }
	end

	if tag == "Stick Bug" or tag == "Stick Nymph" or tag == "Festive Nymph" or tag == "Defense Totem" then
		return { Type = "Stick Bug", Toggle = "quest_stickbug_challenge" }
	end

	const zone = string.match(tag, "In (.+)$")
	if zone then
		return { Type = "Tokens", Toggle = "quest_tokens", Field = zone }
	end

	const toy = TOKEN_TOYS[tag]
	if toy then
		return { Type = "Toy", Toggle = "quest_toys", Toy = toy }
	elseif MONSTERS[tag] then
		return mob(task_info, tag)
	end

	const field, color = TOKEN_FIELDS[tag], TOKEN_COLORS[tag]
	if field or color or ANY_TOKENS[tag] then
		return {
			Type = if tag == "Rage" then "Rage" else "Tokens",
			Toggle = if tag == "Rage" then "quest_rage_tokens" else "quest_tokens",
			Field = field,
			Color = color,
			Any = if field or color then nil else true,
		}
	end

	return nil, `"{tag}" tokens are not supported`
end

--- "Collect 3 Stickers from Sprouts."
const function sticker_total(task_info: any, source: string): (QuestAction?, string?)
	if source == "Puffshroom" then
		return { Type = "Puffshrooms", Toggle = "quest_puffs" }
	elseif source == "Fireflies" then
		return { Type = "Fireflies", Toggle = "quest_fireflies" }
	elseif source == "Sprout" then
		return { Type = "Sprout", Toggle = "quest_sprouts" }
	elseif source == "Windy Bee" then
		return mob(task_info, "Windy Bee")
	elseif source == "Leaves" then
		return { Type = "Leaves", Toggle = "quest_stickers", Any = true }
	elseif source == "Found By Bee" then
		return { Type = "Bee Sticker", Toggle = "quest_stickers_bees", Any = true }
	elseif source == "Found By Tool" then
		return { Type = "Tool", Toggle = "quest_tools", Tool = "Sticker-Seeker" }
	end
	return nil, `Stickers from "{source}" have to be collected manually`
end

const function total(task_info: any): (QuestAction?, string?)
	const tag = task_info.Tag

	if type(tag) == "string" then
		if tag == "LobBounces" or string.find(tag, "LobsCaught", 1, true) then
			return { Type = "Lobs", Toggle = "quest_lobs", Any = true }
		elseif tag == "DamageToPuffshrooms" or tag == "Puffshroom Blessing BuffStacks" then
			return { Type = "Puffshrooms", Toggle = "quest_puffs" }
		elseif tag == "Conversion Links" or tag == "Inspire BuffStacks" or tag == "Focus BuffStacks" then
			return { Type = "Tokens", Toggle = "quest_tokens", Any = true }
		elseif tag == "WindyBlowHits" then
			return mob(task_info, "Windy Bee")
		end

		const upgrade = string.match(tag, "^RBC(.+)Purchased$")
		if upgrade then
			return rbc("Upgrade", upgrade)
		elseif string.sub(tag, 1, 3) == "RBC" then
			return rbc("Round", tag)
		end
	elseif type(tag) == "table" then
		const kind = tag[1]

		if kind == "Petals" then
			const in_field = tag[3] == "InByColor" or tag[3] == "In"
			return {
				Type = "Petals",
				Toggle = "quest_petals",
				Field = if in_field then tag[4] else nil,
				Color = if in_field then tag[5] else tag[3],
			}
		elseif kind == "RuneAnomalies" then
			const rune = RUNE_STATS[tag[2]]
			if rune then
				return {
					Type = "Runes",
					Toggle = "quest_runes",
					Rune = rune,
					Tenacious = tag[2] == "TenaciousBramblesDefeated" or nil,
				}
			end
		elseif kind == "Happenings" and tag[2] == "ChasedFireflies" then
			return { Type = "Fireflies", Toggle = "quest_fireflies" }
		elseif kind == "Pollen" and tag[2] == "Colors" then
			return { Type = "Farm", Toggle = "quest_pollen", Color = tag[3] }
		elseif kind == "Stickers" and tag[2] == "HiddenFound" then
			--only these can be seen with the Sticker-Seeker
			return {
				Type = if tag[3] == "Sticker-Seeker" then "Seeker Sticker" else "Any Wall Sticker",
				Toggle = "quest_stickers",
			}
		elseif kind == "Stickers" and tag[2] == "AnyReceived" then
			return { Type = "Any Wall Sticker", Toggle = "quest_stickers" }
		elseif kind == "Stickers" and tag[2] == "ReceivedBySource" then
			return sticker_total(task_info, tag[3])
		end
	end

	return nil, "Has to be done manually"
end

const function collect_item(task_info: any): (QuestAction?, string?)
	const item = task_info.Item
	const sources = task_info.Source

	for _, source in if type(sources) == "table" then sources else { sources } do
		if source == "Planter" then
			return { Type = "Planter Items", Toggle = "quest_planters", Item = item }
		elseif source == "Puffshroom" then
			return { Type = "Puffshrooms", Toggle = "quest_puffs" }
		elseif source == "Memory Match" then
			return { Type = "Match", Toggle = "quest_memory_match" }
		elseif source == "Bamboo Shoot" or source == "Rosebud" then
			return {
				Type = "Runes",
				Toggle = "quest_runes",
				Rune = if source == "Rosebud" then "Bramble" else "Bamboo Shoots",
			}
		elseif source == "Meteor" then
			return { Type = "Toy", Toggle = "quest_toys", Toy = "Mythic Meteor Shower" }
		elseif TOKEN_TOYS[source] then
			return { Type = "Toy", Toggle = "quest_toys", Toy = TOKEN_TOYS[source] }
		elseif MONSTERS[source] then
			return mob(task_info, source)
		end
	end

	if sources == nil and item then
		if item == "Cog" then
			return rbc("Round", "Cog")
		elseif item == "MoonCharm" then
			return { Type = "Fireflies", Toggle = "quest_fireflies" }
		elseif item == "Stinger" then
			return mob(task_info, "Vicious Bee")
		elseif ITEM_TOYS[item] then
			return { Type = "Toy", Toggle = "quest_toys", Toy = ITEM_TOYS[item] }
		end

		const field, color = TOKEN_FIELDS[item], TOKEN_COLORS[item]
		if field or color or ANY_ITEMS[item] then
			return {
				Type = "Tokens",
				Toggle = "quest_tokens",
				Field = field,
				Color = color,
				Any = if field or color then nil else true,
			}
		end
	end

	return nil, `No known way to get {item or "this item"}`
end

const function sticker_action(
	sticker: StickerSources.Sticker,
	is_field: ((string) -> boolean)?,
	has_bee: ((StickerSources.BeeNeed) -> boolean)?
): (QuestAction?, string?)
	const source, reason = StickerSources.Resolve(sticker, has_bee)
	if not source then
		return nil, reason
	end

	local field: string?
	for _, name in source.Fields or {} do
		if not is_field or is_field(name) then
			field = name
			break
		end
	end

	if source.Fields and not field then
		return nil, `No available field for {sticker.Name}`
	end

	return {
		Type = source.Type,
		Toggle = if source.Type == "Bee Sticker" then "quest_stickers_bees" else "quest_stickers",
		Sticker = sticker.Name,
		Field = field,
		Any = source.Any,
	}
end

--- `sticker`: what an "Obtain To Give" task wants. `is_field`: if a field can be farmed. `has_bee`: if it is in the hive
const function Resolve(
	task_info: any,
	description: string?,
	sticker: StickerSources.Sticker?,
	is_field: ((string) -> boolean)?,
	has_bee: ((StickerSources.BeeNeed) -> boolean)?
): (QuestAction?, string?)
	const kind = task_info.Type

	if kind == "Obtain To Give" and sticker then
		return sticker_action(sticker, is_field, has_bee)
	elseif kind == "Collect Pollen" then
		return pollen(task_info, "Farm", "quest_pollen")
	elseif kind == "Collect Goo" then
		return pollen(task_info, "Goo", "quest_goo")
	elseif kind == "Make Honey" or kind == "Convert Pollen" then
		return { Type = "Farm", Toggle = "quest_pollen", Any = true }
	elseif kind == "Collect Tokens" then
		if task_info.Tag then
			return token(task_info, task_info.Tag)
		end

		const tags = task_info.Tags
		if type(tags) == "table" and tags[1] then
			return token(task_info, tags[1])
		end
		return { Type = "Tokens", Toggle = "quest_tokens", Any = true }
	elseif kind == "Collect Items" then
		return collect_item(task_info)
	elseif kind == "Collect Nectar" then
		return { Type = "Planter Nectar", Toggle = "quest_planters" }
	elseif kind == "Collect Flame Heat" or kind == "Spawn Flames" then
		return { Type = "Flames", Toggle = "quest_flames", Color = "Red" }
	elseif kind == "Pop Bubbles" then
		return { Type = "Bubbles", Toggle = "quest_tokens", Color = "Blue" }
	elseif kind == "Catch Falling Coconuts" then
		return { Type = "Tokens", Toggle = "quest_tokens", Field = "Coconut Field" }
	elseif kind == "Catch Falling Beesmas Lights" then
		return { Type = "Tokens", Toggle = "quest_tokens", Any = true }
	elseif kind == "Catch Mythic Meteors" then
		return { Type = "Toy", Toggle = "quest_toys", Toy = "Mythic Meteor Shower" }
	elseif kind == "Have Total" then
		return total(task_info)
	elseif kind == "Defeat Monsters" then
		const name = task_info.MonsterType
		if RBC_ONLY[name] then
			return rbc("Monster", name)
		elseif string.find(name, "Ant", 1, true) and not string.find(name, "Mantis", 1, true) then
			return { Type = "Ant", Toggle = "quest_ants", MonsterType = name }
		end
		return mob(task_info, name)
	elseif kind == "Get Score" then
		return { Type = "Ant", Toggle = "quest_ants" }
	elseif kind == "Defeat Snowbear" then
		return { Type = "Snowbear", Toggle = "quest_snowbear" }
	elseif kind == "Defeat Puffshrooms" or kind == "Deal Damage To A Single Puffshroom" then
		return {
			Type = "Puffshrooms",
			Toggle = "quest_puffs",
			Field = task_info.Zone,
			Rarity = task_info.Rarity,
			Level = task_info.Level,
		}
	elseif kind == "Complete RBC Quests" then
		return rbc("Quest", task_info.Tag)
	elseif kind == "Use Toy" then
		return { Type = "Toy", Toggle = "quest_toys", Toy = task_info.Toy }
	elseif kind == "Match Pairs" then
		return { Type = "Match", Toggle = "quest_memory_match" }
	elseif kind == "Donate To Wind Shrine" then
		return { Type = "Donate", Toggle = "quest_windshrine", Item = task_info.Item }
	elseif kind == "Craft Ingredients" then
		return { Type = "Craft", Toggle = "quest_craft" }
	elseif kind == "Share Jelly Beans" then
		return { Type = "Share", Toggle = "quest_share_beans" }
	elseif kind == "Give Presents" then
		return { Type = "Present", Toggle = "quest_presents" }
	elseif kind == "Feed Treats" then
		return { Type = "Feed", Toggle = "quest_feed_bees" }
	elseif kind == "Use Items" then
		const item = task_info.Item
		if item == "RoyalJelly" then
			return { Type = "RJ", Toggle = "quest_rj", Item = item }
		elseif TREATS[item] or description and string.find(description, "Feed", 1, true) then
			return { Type = "Feed", Toggle = "quest_feed_bees", Item = item }
		end
		return { Type = "Items", Toggle = "quest_items", Item = item }
	elseif kind == "Have Bees" and task_info.Level then
		return { Type = "Level", Toggle = "quest_level_bees", Level = task_info.Level, BeeType = task_info.BeeType }
	end

	return nil, "Has to be done manually"
end

return { Resolve = Resolve }
