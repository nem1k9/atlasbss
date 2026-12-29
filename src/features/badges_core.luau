--!strict
--picks the field for the next badge, without roblox access

export type Badge = {
	read Field: string,
	--- Tier that is farmed, 1 is the lowest
	read Tier: number,
	read Left: number,
}

export type Priority = "Highest Level" | "Lowest Level" | "Lowest Pollen Needed"

const function is_better(a: Badge, b: Badge, priority: Priority): boolean
	if priority == "Highest Level" and a.Tier ~= b.Tier then
		return a.Tier > b.Tier
	elseif priority == "Lowest Level" and a.Tier ~= b.Tier then
		return a.Tier < b.Tier
	elseif a.Left ~= b.Left then
		return a.Left < b.Left
	end
	return a.Field < b.Field
end

--- `current` is the badge that is farmed already, it stays until it's done to not change fields all the time
const function Pick(badges: { Badge }, priority: Priority, current: string?): string?
	local best: Badge?
	for _, badge in badges do
		if badge.Field == current then
			return current
		elseif not best or is_better(badge, best, priority) then
			best = badge
		end
	end
	return if best then best.Field else nil
end

return { Pick = Pick }
