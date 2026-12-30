--!strict
-- Picks what to buy next. No Roblox access here so it can be tested.

export type Item = { Slot: string, Cost: number }
--- `Slots` is how many hive slots there should be
export type Step = { Name: string, Slots: number? }
export type Cost = { Category: string, Type: string?, Amount: number }
export type Info = {
	Costs: { Cost },
	--- False when quests or badges are missing
	Allowed: boolean,
}
export type Missing = { Name: string?, Have: number, Need: number }
export type Target = {
	Step: Step,
	Info: Info,
	--- `Name` is nil for honey
	Missing: { Missing },
	Ready: boolean,
}

export type Recipe = { Requirements: { any }?, Ingredients: { { Type: string, Amount: number } } }

--- How many of a slot are useful, only one of the other ones can be equipped
const SLOT_LIMITS: { [string]: number? } = { Planter = 3 }
const MAX_CRAFT_DEPTH = 3
const HIVE_COLUMNS = 5

const SUFFIXES = { k = 1e3, m = 1e6, b = 1e9, t = 1e12, qd = 1e15 }

--- "1.5T" -> 1500000000000
const function ParseHoney(text: string): number?
	const clean = string.lower((string.gsub(text, "[%s,]", "")))
	if clean == "" then
		return 0
	end

	const number, suffix = string.match(clean, "^(%d*%.?%d+)(%a*)$")
	const amount = if number then tonumber(number) else nil
	const scale = if suffix == "" then 1 else (SUFFIXES :: { [string]: number? })[suffix or ""]
	return if amount and scale then amount * scale else nil
end

--- "Rake, Slots 30" -> the steps and the names that don't exist
const function ParseRoute(text: string, items: { [string]: Item }): ({ Step }, { string })
	const names: { [string]: string } = {}
	for name in items do
		names[string.lower(name)] = name
	end

	const steps: { Step }, unknown: { string } = {}, {}
	for _, part in string.split(string.gsub(text, "\n", ","), ",") do
		const entry = string.match(part, "^%s*(.-)%s*$") or ""
		if entry == "" then
			continue
		end

		const name = names[string.lower(entry)]
		const slots = tonumber(string.match(string.lower(entry), "^slots%s+(%d+)$") or "")
		if name then
			table.insert(steps, { Name = name })
		elseif slots then
			table.insert(steps, { Name = `Slots {slots}`, Slots = slots })
		else
			table.insert(unknown, entry)
		end
	end
	return steps, unknown
end

--- True if enough better ones for the same slot are already owned, buying an item also equips it
const function Superseded(name: string, owned: { [string]: boolean? }, items: { [string]: Item }): boolean
	const item = items[name]
	if not item then
		return false
	end

	local better = 0
	for other in owned do
		const info = items[other]
		if info and info.Slot == item.Slot and info.Cost > item.Cost then
			better += 1
		end
	end
	return better >= (SLOT_LIMITS[item.Slot] or 1)
end

--- The first step that only needs honey, or the first one of all if every step needs something else.
--- Materials of the steps that were skipped are never used for a later one.
--- Also returns the first step that waits for materials
const function Next(
	steps: { Step },
	is_done: (Step) -> boolean,
	get_info: (Step) -> Info?,
	have: (item: string) -> number,
	honey: number
): (Target?, Target?)
	const reserved: { [string]: number } = {}
	local first: Target?

	for _, step in steps do
		const info = if is_done(step) then nil else get_info(step)
		if not info then
			continue
		end

		const missing: { Missing } = {}
		local blocked = not info.Allowed
		local honey_cost = 0

		for _, cost in info.Costs do
			const name = cost.Type
			if cost.Category == "Honey" then
				honey_cost += cost.Amount
			elseif name then
				const amount = have(name)
				if amount - (reserved[name] or 0) < cost.Amount then
					blocked = true
				end
				if amount < cost.Amount then
					table.insert(missing, { Name = name, Have = amount, Need = cost.Amount })
				end
			end
		end

		if honey < honey_cost then
			table.insert(missing, 1, { Have = math.max(honey, 0), Need = honey_cost })
		end

		const target = { Step = step, Info = info, Missing = missing, Ready = not blocked and honey >= honey_cost }
		if not blocked then
			return target, first
		end

		first = first or target
		for _, cost in info.Costs do
			if cost.Type and cost.Category ~= "Honey" then
				reserved[cost.Type] = (reserved[cost.Type] or 0) + cost.Amount
			end
		end
	end
	return first, first
end

--- What to craft so that the missing materials get less, ingredients can be crafted too.
--- `keep` are materials that can't be used up
const function PlanCraft(
	missing: { Missing },
	recipes: { [string]: Recipe? },
	have: (item: string) -> number,
	keep: { [string]: number? },
	unlocked: (Recipe) -> boolean,
	max: number
): (string?, number)
	const function plan(item: string, amount: number, depth: number): (string?, number)
		const recipe = recipes[item]
		if not recipe or depth > MAX_CRAFT_DEPTH or amount < 1 or not unlocked(recipe) then
			return nil, 0
		end

		local count = math.min(math.ceil(amount), max)
		for _, ingredient in recipe.Ingredients do
			const free = have(ingredient.Type) - (keep[ingredient.Type] or 0)
			count = math.min(count, math.floor(math.max(free, 0) / ingredient.Amount))
		end
		if count >= 1 then
			return item, count
		end

		for _, ingredient in recipe.Ingredients do
			const free = have(ingredient.Type) - (keep[ingredient.Type] or 0)
			if free < ingredient.Amount then
				const wanted = ingredient.Amount * math.min(math.ceil(amount), max) - free
				const name, times = plan(ingredient.Type, wanted, depth + 1)
				if name then
					return name, times
				end
				--the other ingredients are useless without this one
				return nil, 0
			end
		end
		return nil, 0
	end

	for _, item in missing do
		if item.Name then
			const name, count = plan(item.Name, item.Need - item.Have, 1)
			if name then
				return name, count
			end
		end
	end
	return nil, 0
end

--- The first hive slot that is unlocked and has no bee
const function EmptyCell(honeycomb: { [string]: { [string]: any }? }, unlocked: number): (number?, number?)
	for index = 0, unlocked - 1 do
		const x, y = index % HIVE_COLUMNS + 1, index // HIVE_COLUMNS + 1
		const column = honeycomb[`x{x}`]
		const bee = if column then column[`y{y}`] else nil
		if type(bee) ~= "table" or bee.Type == "Empty" then
			return x, y
		end
	end
	return nil, nil
end

return {
	PlanCraft = PlanCraft,
	EmptyCell = EmptyCell,
	ParseHoney = ParseHoney,
	ParseRoute = ParseRoute,
	Superseded = Superseded,
	Next = Next,
}
