--math for the rune anomalies: where a light is going to be, and which way to walk without touching what hurts

export type Point = { X: number, Z: number }
export type Hazard = { X: number, Z: number, Radius: number }
export type LightPath = { Start: number, Points: { { number } } }

const DIRECTIONS = 24
const MARGIN = 2
const LOOK_AHEAD = { 3, 6, 10 }
const HIT_COST = 40
const TURN_COST = 2
--a light is only sent now and then, the game moves it on for this long
const MAX_EXTRAPOLATION = 0.3

const function Distance(a: Point, b: Point): number
	const dx, dz = a.X - b.X, a.Z - b.Z
	return math.sqrt(dx * dx + dz * dz)
end

--- "start;x,z,time;x,z,time", the way an angry light takes
const function ReadPath(text: string): LightPath?
	const parts = string.split(text, ";")
	const start = tonumber(parts[1])
	if not start then
		return nil
	end

	const points = {}
	for i = 2, #parts do
		const values = string.split(parts[i], ",")
		const x, z, time = tonumber(values[1]), tonumber(values[2]), tonumber(values[3])
		if not x or not z or not time then
			return nil
		end
		table.insert(points, { x, z, time })
	end

	return if #points >= 2 then { Start = start, Points = points } else nil
end

const function PathSpot(path: LightPath, elapsed: number): Point
	const points = path.Points
	for i = 2, #points do
		const from, to = points[i - 1], points[i]
		if elapsed <= to[3] then
			const length = to[3] - from[3]
			const part = if length <= 0 then 1 else math.clamp((elapsed - from[3]) / length, 0, 1)
			return { X = from[1] + (to[1] - from[1]) * part, Z = from[2] + (to[2] - from[2]) * part }
		end
	end

	const last = points[#points]
	return { X = last[1], Z = last[2] }
end

--- Where a light is `ahead` seconds from `now`
const function LightSpot(
	pos: Point,
	velocity: Point?,
	sent_at: number?,
	path: LightPath?,
	now: number,
	ahead: number
): Point
	if path then
		const elapsed = now + ahead - path.Start
		if elapsed >= 0 and elapsed <= path.Points[#path.Points][3] then
			return PathSpot(path, elapsed)
		end
	end

	if not velocity then
		return pos
	end

	const age = if sent_at then math.clamp(now - sent_at, 0, MAX_EXTRAPOLATION) else 0
	const time = age + ahead
	return { X = pos.X + velocity.X * time, Z = pos.Z + velocity.Z * time }
end

--- How deep a point is inside of the hazards, 0 if it's safe
const function Danger(point: Point, hazards: { Hazard }, margin: number?): number
	local worst = 0
	for _, hazard in hazards do
		worst = math.max(worst, hazard.Radius + (margin or MARGIN) - Distance(point, hazard))
	end
	return worst
end

--- The direction to walk in, nil to stay. `last` is the previous direction, so it doesn't turn back and forth
const function Steer(me: Point, goal: Point, hazards: { Hazard }, last: Point?): Point?
	const distance = Distance(me, goal)
	const danger = Danger(me, hazards)
	if distance < 1.5 and danger <= 0 then
		return nil
	end

	local best: Point?
	local best_cost = math.huge

	const function try(x: number, z: number)
		local cost = 0
		for _, length in LOOK_AHEAD do
			--no need to look past the goal
			const step = if danger > 0 then length else math.min(length, distance)
			const point = { X = me.X + x * step, Z = me.Z + z * step }
			cost += Danger(point, hazards) * HIT_COST + Distance(point, goal)
		end

		if last then
			cost += (1 - (x * last.X + z * last.Z)) * TURN_COST
		end

		if cost < best_cost then
			best, best_cost = { X = x, Z = z }, cost
		end
	end

	if distance > 0.1 then
		try((goal.X - me.X) / distance, (goal.Z - me.Z) / distance)
	end
	for i = 1, DIRECTIONS do
		const angle = i / DIRECTIONS * math.pi * 2
		try(math.cos(angle), math.sin(angle))
	end

	--waiting in front of a hazard is fine when every way goes through one
	if danger <= 0 then
		const stay = distance * #LOOK_AHEAD + TURN_COST * 2
		if best_cost > stay + HIT_COST then
			return nil
		end
	end
	return best
end

--- Where a wave of vines will be `ahead` seconds from `now` as circles, or nothing if it's over or can't be dodged by moving
const function WaveHazards(
	wave: { From: Point, Dir: Point, Dist: number, Speed: number, Start: number },
	now: number,
	seconds: number,
	radius: number
): { Hazard }
	const hazards = {}
	const from = math.max(0, (now - wave.Start) * wave.Speed)
	const to = math.min(wave.Dist, (now + seconds - wave.Start) * wave.Speed)

	for length = from, to, radius do
		table.insert(hazards, {
			X = wave.From.X + wave.Dir.X * length,
			Z = wave.From.Z + wave.Dir.Z * length,
			Radius = radius,
		})
	end
	return hazards
end

return {
	Distance = Distance,
	ReadPath = ReadPath,
	PathSpot = PathSpot,
	LightSpot = LightSpot,
	Danger = Danger,
	Steer = Steer,
	WaveHazards = WaveHazards,
}
