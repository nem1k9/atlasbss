--!strict
-- No Roblox access here so it can be tested.

export type RankedPlanter = { Cost: number, Color: string? }

--- The best planters that are owned, best first. Two that cost the same are sorted by the hive color
const function BestPlanters(
	owned: { [string]: boolean? },
	planters: { [string]: RankedPlanter },
	color: string,
	limit: number
): { string }
	const names: { string } = {}
	for name in owned do
		if planters[name] then
			table.insert(names, name)
		end
	end

	table.sort(names, function(a, b)
		const left, right = planters[a], planters[b]
		if left.Cost ~= right.Cost then
			return left.Cost > right.Cost
		elseif (left.Color == color) ~= (right.Color == color) then
			return left.Color == color
		end
		return a < b
	end)

	for i = #names, limit + 1, -1 do
		names[i] = nil
	end
	return names
end

--- Keeps the slots that already have one of the best planters and puts the other ones in the rest.
--- A slot is nil when there is nothing better for it
const function FillSlots(slots: { string }, best: { string }): { string? }
	const result: { [number]: string? } = {}
	const used: { [string]: boolean? } = {}

	for i, name in slots do
		if table.find(best, name) and not used[name] then
			result[i] = name
			used[name] = true
		end
	end

	for i in slots do
		if result[i] then
			continue
		end
		for _, name in best do
			if not used[name] then
				result[i] = name
				used[name] = true
				break
			end
		end
	end
	return result
end

return {
	BestPlanters = BestPlanters,
	FillSlots = FillSlots,
}
