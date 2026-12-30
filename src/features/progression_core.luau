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

--- True if something better for the same slot is already owned, buying an item also equips it
const function Superseded(name: string, owned: { [string]: boolean? }, items: { [string]: Item }): boolean
	const item = items[name]
	for other in owned do
		const info = items[other]
		if info and item and info.Slot == item.Slot and info.Cost > item.Cost then
			return true
		end
	end
	return false
end

--- The first step that only needs honey, or the first one of all if every step needs something else.
--- Materials of the steps that were skipped are never used for a later one.
const function Next(
	steps: { Step },
	is_done: (Step) -> boolean,
	get_info: (Step) -> Info?,
	have: (item: string) -> number,
	honey: number
): Target?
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
			return target
		end

		first = first or target
		for _, cost in info.Costs do
			if cost.Type and cost.Category ~= "Honey" then
				reserved[cost.Type] = (reserved[cost.Type] or 0) + cost.Amount
			end
		end
	end
	return first
end

return {
	ParseHoney = ParseHoney,
	ParseRoute = ParseRoute,
	Superseded = Superseded,
	Next = Next,
}
