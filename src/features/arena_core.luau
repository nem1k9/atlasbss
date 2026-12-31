--where to stand in a boss fight; no Roblox access, so it can be tested alone

const Closest = require("@s/features/keep_away_core").Closest

const STEP = 8
const MARGIN = 3
--points further away than this are not worth looking at
const LOOK = 90
--how much room an escape tries to get on top of the radius
const EXTRA = 4
--how much further than the radius the player runs when passing a boss
const PASS_ROOM = 20

type Point = { X: number, Z: number }
export type ArenaHazard = { X: number, Z: number, R: number }
export type ArenaArea = { X: number, Z: number, HalfX: number, HalfZ: number }

--room left between the straight way and the nearest hazard, negative when it goes through one
const function Room(from: Point, to: Point, hazards: { ArenaHazard }): number
	local room = math.huge
	for _, hazard in hazards do
		room = math.min(room, Closest(from, to, hazard) - hazard.R)
	end
	return room
end

const function Inside(point: Point, area: ArenaArea): boolean
	return math.abs(point.X - area.X) <= area.HalfX and math.abs(point.Z - area.Z) <= area.HalfZ
end

const function Clamp(point: Point, area: ArenaArea): Point
	return {
		X = math.clamp(point.X, area.X - area.HalfX, area.X + area.HalfX),
		Z = math.clamp(point.Z, area.Z - area.HalfZ, area.Z + area.HalfZ),
	}
end

--[[
	The best point of the area to run to: out of every hazard, on the way that stays furthest from them,
	then not further from the boss than `reach`, then the nearest. Without a safe point: the one with the most room.
]]
const function Escape(me: Point, hazards: { ArenaHazard }, area: ArenaArea, boss: Point?, reach: number): Point
	const half_x, half_z = math.max(area.HalfX - MARGIN, 0), math.max(area.HalfZ - MARGIN, 0)
	local best = Clamp(me, area)
	local best_room, best_way, best_cost = -math.huge, -math.huge, math.huge

	for x = area.X - half_x, area.X + half_x, STEP do
		if math.abs(x - me.X) > LOOK then
			continue
		end

		for z = area.Z - half_z, area.Z + half_z, STEP do
			if math.abs(z - me.Z) > LOOK then
				continue
			end

			const point = { X = x, Z = z }
			const room = math.min(Room(point, point, hazards), EXTRA)
			--whole studs, so a slightly wider way does not cost a much longer walk
			const way = math.floor(math.min(Room(me, point, hazards), EXTRA))
			local cost = Closest(me, me, point)
			if boss then
				cost += 2 * math.max(Closest(point, point, boss) - reach, 0)
			end

			local better = room > best_room
			if room == best_room then
				better = way > best_way or way == best_way and cost < best_cost
			end
			if better then
				best, best_room, best_way, best_cost = point, room, way, cost
			end
		end
	end
	return best
end

--a chosen way stays good until a hazard moves to its end or closer to the way than we already are
const function Good(me: Point, goal: Point, hazards: { ArenaHazard }): boolean
	return Closest(me, me, goal) >= 2
		and Room(goal, goal, hazards) >= 0
		and Room(me, goal, hazards) >= math.min(Room(me, me, hazards), 0) - 1
end

--a point further along a circle around the boss: a target that keeps moving is hard to hit
const function Circle(me: Point, boss: Point, distance: number, sense: number, area: ArenaArea): Point?
	const angle = math.atan2(me.Z - boss.Z, me.X - boss.X) + sense * 0.6
	const point = { X = boss.X + math.cos(angle) * distance, Z = boss.Z + math.sin(angle) * distance }
	return if Inside(point, area) then point else nil
end

--[[
	For a tunnel along X, where the only way past the boss is right next to it: where to run to get to the long side of it.
	`first` is true until that was done once, `boss` is then the place where it will come down if it isn't there yet.
	Later it's only done when the boss leaves no room behind the player. Nil when there is nothing to do.
]]
const function Pass(me: Point, boss: Point, area: ArenaArea, keep: number, first: boolean): Point?
	const west, east = boss.X - (area.X - area.HalfX), area.X + area.HalfX - boss.X
	const on_east = me.X >= boss.X
	const mine, other = if on_east then east else west, if on_east then west else east
	const distance = math.abs(me.X - boss.X)

	local to_east = on_east
	if first then
		to_east = east >= west
		if to_east == on_east and distance >= keep + PASS_ROOM - 3 then
			return nil
		end
	elseif mine < keep + EXTRA and other > keep + PASS_ROOM then
		to_east = not on_east
	else
		return nil
	end

	const half_z = math.max(area.HalfZ - MARGIN, 0)
	return {
		X = Clamp({ X = boss.X + (if to_east then 1 else -1) * (keep + PASS_ROOM), Z = 0 }, area).X,
		--along the wall that is further from it
		Z = area.Z + (if boss.Z > area.Z then -half_z else half_z),
	}
end

return {
	Pass = Pass,
	Room = Room,
	Inside = Inside,
	Clamp = Clamp,
	Escape = Escape,
	Good = Good,
	Circle = Circle,
}
