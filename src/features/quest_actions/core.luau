--no game access in here, so it can be tested outside of the game

export type ActionQuest = {
	Type: string,
	Title: string?,
	NPC: string?,
	--- What is left to do
	Amount: number?,

	Item: string?,
	Toy: string?,
	Tool: string?,
	Level: number?,
	BeeType: string?,

	--- Set by auto progression: allowed without the setting for quests
	Force: boolean?,
	--- Start of the console lines, "Auto Quest" without it
	Label: string?,
	--- Honey that can't be spent
	Keep: number?,
}

export type QuestActionResult = "ok" | "failed" | "cancelled"

export type HiveBee = {
	Type: string,
	Lvl: number,
	Traits: { string }?,
	Mutas: { [string]: unknown }?,
	Equips: { unknown }?,
}

export type Honeycomb = { [string]: { [string]: HiveBee? }? }

export type HiveCell = {
	X: number,
	Y: number,
	Bee: HiveBee,
}

export type BlenderRecipe = {
	Time: number,
	Requirements: { any },
	Ingredients: { { Type: string, Amount: number } },
}

const RETRY_SECONDS = 60
const RETRY_MAX_SECONDS = 1800

--every bee here is common or rare
const RJ_BEES: { [string]: boolean? } = {
	Basic = true,
	Bomber = true,
	Brave = true,
	Bumble = true,
	Cool = true,
	Hasty = true,
	Looker = true,
	Rad = true,
	Rascal = true,
	Stubborn = true,
}

const function Key(quest: ActionQuest): string
	return `{quest.Type}:{quest.Item or quest.Toy or quest.Tool or quest.Level or ""}:{quest.BeeType or ""}`
end

--- What is left as a whole number, 0 if it isn't known
const function Remaining(quest: ActionQuest): number
	const amount = quest.Amount
	--nan is never bigger than 0
	return if type(amount) == "number" and amount > 0 and amount < math.huge then math.ceil(amount) else 0
end

const function Backoff(failures: number): number
	return math.min(RETRY_SECONDS * 2 ^ math.max(failures - 1, 0), RETRY_MAX_SECONDS)
end

const function has(list: { unknown }?): boolean
	return list ~= nil and next(list) ~= nil
end

const function IsGifted(bee: HiveBee): boolean
	return bee.Traits ~= nil and table.find(bee.Traits, "Gifted") ~= nil
end

const function Cells(honeycomb: Honeycomb): { HiveCell }
	const cells = {}
	for x = 1, 5 do
		const column = honeycomb[`x{x}`]
		if not column then
			continue
		end

		for y = 1, 10 do
			const bee = column[`y{y}`]
			if bee and type(bee.Type) == "string" then
				table.insert(cells, { X = x, Y = y, Bee = bee })
			end
		end
	end
	return cells
end

--- The lowest bee under the level, treats go there first
const function LevelTarget(cells: { HiveCell }, level: number, bee_type: string?): HiveCell?
	local best: HiveCell?
	for _, cell in cells do
		const bee = cell.Bee
		if bee.Lvl < level and (not bee_type or bee.Type == bee_type) and (not best or bee.Lvl < best.Bee.Lvl) then
			best = cell
		end
	end
	return best
end

--- The lowest bee, bees with mutations only if there is nothing else because a treat can replace the mutation
const function FeedTarget(cells: { HiveCell }): HiveCell?
	local best: HiveCell?
	for _, cell in cells do
		if best then
			const mutated, best_mutated = has(cell.Bee.Mutas :: any), has(best.Bee.Mutas :: any)
			if mutated ~= best_mutated then
				if mutated then
					continue
				end
			elseif cell.Bee.Lvl >= best.Bee.Lvl then
				continue
			end
		end
		best = cell
	end
	return best
end

--- `blacklist` uses the names from the setting (BasicBee), `in_combo` protects hive combos
const function CanRJ(cell: HiveCell, blacklist: { [string]: boolean? }, in_combo: (number, number) -> boolean): boolean
	const bee = cell.Bee
	return RJ_BEES[bee.Type] == true
		and not blacklist[`{bee.Type}Bee`]
		and not IsGifted(bee)
		and not has(bee.Mutas :: any)
		and not has(bee.Equips)
		and not in_combo(cell.X, cell.Y)
end

const function TreatsNeeded(bond: number, treat_value: number, multiplier: number, liked: boolean): number
	const value = treat_value * (if liked then 2 else 1) * multiplier
	return if value > 0 then math.ceil(bond / value) else 0
end

--cheapest first, the other recipes need ingredients that are too rare to craft on their own
const RECIPE_TIERS = {
	{ "Gumdrops" },
	{ "MoonCharm" },
	{ "RedExtract", "BlueExtract", "Enzymes", "Oil", "Glue" },
}

--- Returns the recipe and how many can be made
const function PickRecipe(
	recipes: { [string]: BlenderRecipe? },
	eggs: { [string]: number? },
	unlocked: (BlenderRecipe) -> boolean,
	amount: number
): (string?, number)
	for _, tier in RECIPE_TIERS do
		local best: string?
		local best_count = 0

		for _, name in tier do
			const recipe = recipes[name]
			if not recipe or not unlocked(recipe) then
				continue
			end

			local count = math.huge
			for _, ingredient in recipe.Ingredients do
				count = math.min(count, math.floor((eggs[ingredient.Type] or 0) / ingredient.Amount))
			end

			if count >= 1 and count < math.huge and count > best_count then
				best, best_count = name, count
			end
		end

		if best then
			return best, math.min(best_count, amount)
		end
	end
	return nil, 0
end

return {
	Key = Key,
	Remaining = Remaining,
	Backoff = Backoff,
	Cells = Cells,
	IsGifted = IsGifted,
	LevelTarget = LevelTarget,
	FeedTarget = FeedTarget,
	CanRJ = CanRJ,
	TreatsNeeded = TreatsNeeded,
	PickRecipe = PickRecipe,
}
