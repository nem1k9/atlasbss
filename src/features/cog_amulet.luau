-- Compares cog amulets, no game access in here

export type AmuletMod = {
	read Type: string,
	read Value: number?,
	read Params: { read Color: unknown?, read Tag: string? }?,
}

export type Amulet = {
	read Category: string?,
	read Type: string,
	read Mods: { AmuletMod },
}

export type AmuletStat = {
	read Name: string,
	read ID: string,
	read Type: string,
	--best roll of a supreme amulet
	read Max: number,
	read Color: string?,
	read Tag: string?,
	--counts for any color
	read AnyColor: boolean?,
}

type StatOptions = {
	Color: string?,
	Tag: string?,
	AnyColor: boolean?,
}

const function stat(name: string, id: string, type: string, max: number, extra: StatOptions?): AmuletStat
	const options: StatOptions = extra or {}
	return {
		Name = name,
		ID = "amulet_cog_" .. id,
		Type = type,
		Max = max,
		Color = options.Color,
		Tag = options.Tag,
		AnyColor = options.AnyColor,
	}
end

const Stats: { AmuletStat } = {
	stat("Capacity", "capacity", "ContainerSpace", 250000),
	stat("Bee Attack %", "attack_percent", "BeeAttackMultiplier", 0.15),
	stat("Bee Attack", "attack", "BeeAttack", 2, { AnyColor = true }),

	stat("Pollen", "pollen", "PollenBonus", 0.1),
	stat("White Pollen", "white", "PollenBonus", 0.3, { Color = "White" }),
	stat("Red Pollen", "red", "PollenBonus", 0.3, { Color = "Red" }),
	stat("Blue Pollen", "blue", "PollenBonus", 0.3, { Color = "Blue" }),

	stat("Bubble Pollen", "bubble", "PollenBonus", 0.3, { Tag = "Bubble" }),
	stat("Flame Pollen", "flame", "PollenBonus", 0.3, { Tag = "Flame" }),
	stat("Bee Gather Pollen", "gather", "PollenBonus", 0.3, { Tag = "Bee Gather" }),
	stat("Mark Ability Pollen", "mark", "PollenBonus", 0.2, { Tag = "Mark Ability" }),
	stat("Event Bee Pollen", "event", "PollenBonus", 0.2, { Tag = "Event Bee" }),

	stat("Super-Crit Power", "supercrit", "SuperCritPower", 0.25),
	stat("Honey From Tokens", "tokens", "HoneyFromTokens", 0.75),
	stat("Nectar", "nectar", "NectarMultiplier", 0.05),
	stat("Ability Token Lifespan", "lifespan", "AbilityTokenLifespan", 0.1),

	stat("Instant White Conversion", "convert_white", "PollenConversion", 0.05, { Color = "White" }),
	stat("Instant Red Conversion", "convert_red", "PollenConversion", 0.05, { Color = "Red" }),
	stat("Instant Blue Conversion", "convert_blue", "PollenConversion", 0.05, { Color = "Blue" }),
}

const TIERS = { "Bronze", "Silver", "Gold", "Diamond", "Supreme" }

const function IsCog(name: string): boolean
	return string.find(name, "Cog Amulet", 1, true) ~= nil
end

const function tier(amulet: Amulet): number
	for i, name in TIERS do
		if string.find(amulet.Type, name, 1, true) then
			return i
		end
	end
	return 0
end

const function matches(mod: AmuletMod, stat: AmuletStat): boolean
	const params = mod.Params
	const color = if params then params.Color else nil
	const tag = if params then params.Tag else nil
	return mod.Type == stat.Type and tag == stat.Tag and (stat.AnyColor == true or color == stat.Color)
end

--- Every stat is worth its share of the best roll, times how much the player wants it
const function Score(amulet: Amulet, weights: { [string]: number? }): number
	local score = 0
	for _, mod in amulet.Mods do
		for _, stat in Stats do
			if matches(mod, stat) then
				score += (weights[stat.ID] or 0) * (mod.Value or 0) / stat.Max
				break
			end
		end
	end
	return score
end

export type AmuletSettings = {
	read keep_old: boolean?,
	read weights: { [string]: number? },
}

--- true = equip the new one, false = keep the old one, nil = the player has to choose
const function Decide(new: Amulet, old: Amulet?, settings: AmuletSettings): boolean?
	if not old or type(old.Type) ~= "string" or type(old.Mods) ~= "table" or #old.Mods == 0 then
		return true
	elseif settings.keep_old then
		return false
	end

	for _, weight in settings.weights do
		if weight and weight > 0 then
			return Score(new, settings.weights) > Score(old, settings.weights)
		end
	end

	--nothing is configured, so only the rank says which one is better
	const new_tier, old_tier = tier(new), tier(old)
	return if new_tier == old_tier then nil else new_tier > old_tier
end

return {
	Stats = Stats,
	IsCog = IsCog,
	Score = Score,
	Decide = Decide,
}
