--which amulet is better; no Roblox access, so it can be tested alone

export type AmuletMod = {
	Type: string,
	Value: any,
	Params: { Color: string?, Zone: string?, Tag: string? }?,
}

--- A definition is a mod with a value range, or a pool that some of its mods are picked from.
export type AmuletDef = {
	Type: string?,
	Value: { number }?,
	Params: { Color: string?, Zone: string?, Tag: string? }?,
	Pool: { AmuletDef }?,
}

export type AmuletRules = {
	--- Stats that count, all of them when empty.
	Wanted: { [string]: boolean? },
	--- The new amulet has to have this many of them.
	MinWanted: number,
	--- 1 is bronze, 5 is supreme.
	MinTier: number,
}

const TIERS = { "Bronze", "Silver", "Gold", "Diamond", "Supreme" }

--an amulet has to be better by more than a rounding error
const MIN_GAIN = 0.005

const NAMES: { [string]: string? } = {
	BaseProductionRate = "Convert Rate",
	BeeAttack = "Bee Attack",
	GooAmount = "Goo",
	GooConversion = "Goo Conversion",
	HoneyFromTokens = "Honey From Tokens",
	BattleBondMultiplier = "Bond From Battle",
	BaseConversionRate = "Convert Amount",
	DamageReduction = "Defense",
	PollenBonus = "Pollen",
	PlayerMovespeed = "Player Movespeed",
	CriticalChance = "Critical Chance",
	CriticalPower = "Critical Power",
}

--- Name of a stat as it is shown in the menu.
const function Name(mod: AmuletMod | AmuletDef): string
	const params = mod.Params
	const name = NAMES[mod.Type or ""] or mod.Type or "?"
	if params then
		if params.Zone then
			return params.Zone
		end
		const kind = params.Color or params.Tag
		if kind then
			return `{kind} {name}`
		end
	end
	return name
end

const function Tier(kind: string): number
	return table.find(TIERS, string.match(kind, "^%a+") or "") or 0
end

--- Highest value of every stat over all definitions of a group.
const function Ranges(definitions: { { AmuletDef } }): { [string]: number }
	const ranges: { [string]: number } = {}
	const function walk(list: { AmuletDef })
		for _, def in list do
			if def.Pool then
				walk(def.Pool)
			elseif def.Type and type(def.Value) == "table" then
				const name = Name(def)
				ranges[name] = math.max(ranges[name] or 0, def.Value[#def.Value])
			end
		end
	end
	for _, list in definitions do
		walk(list)
	end
	return ranges
end

--- Every stat is worth its part of the best possible value; also returns how many wanted stats there are.
const function Score(mods: { AmuletMod }, rules: AmuletRules, ranges: { [string]: number }): (number, number)
	const all = next(rules.Wanted) == nil
	local score, count = 0, 0
	for _, mod in mods do
		const value = tonumber(mod.Value) or 0
		const name = Name(mod)
		if value > 0 and (all or rules.Wanted[name]) then
			const top = ranges[name] or 0
			score += if top > 0 then value / top else 0
			count += 1
		end
	end
	return score, count
end

--- True when the new amulet should replace the old one.
const function ShouldTake(
	kind: string,
	mods: { AmuletMod },
	old: { AmuletMod }?,
	rules: AmuletRules,
	ranges: { [string]: number }
): boolean
	if not old then
		return true
	end

	const tier = Tier(kind)
	const score, count = Score(mods, rules, ranges)
	if tier > 0 and tier < rules.MinTier or next(rules.Wanted) ~= nil and count < rules.MinWanted then
		return false
	end
	return score > Score(old, rules, ranges) + MIN_GAIN
end

return {
	Name = Name,
	Tier = Tier,
	Ranges = Ranges,
	Score = Score,
	ShouldTake = ShouldTake,
}
