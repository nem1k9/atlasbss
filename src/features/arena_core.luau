--where to stand in a boss fight; no Roblox access, so it can be tested alone

const Closest = require("@s/features/keep_away_core").Closest

const STEP = 8
const MARGIN = 3
--points further away than this are not worth looking at
const LOOK = 90
--how much room an escape tries to get on top of the radius
const EXTRA = 4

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

return {
	Room = Room,
	Inside = Inside,
	Clamp = Clamp,
	Escape = Escape,
	Good = Good,
	Circle = Circle,
}
