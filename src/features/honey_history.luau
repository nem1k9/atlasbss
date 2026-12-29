const Honey = require("@s/services").LocalPlayer.CoreStats.Honey

const SAMPLE_SECONDS = 60
const MAX_SAMPLES = 12 * 60

export type Sample = {
	read Time: number,
	--- Honey per hour
	read Rate: number,
}

const samples: { Sample } = {}
local last_honey: number?
local last_sample = 0
local gained = 0

const function add_sample(now: number)
	table.insert(samples, { Time = os.time(), Rate = gained / math.max(now - last_sample, 1) * 3600 })
	if #samples > MAX_SAMPLES then
		table.remove(samples, 1)
	end

	last_sample = now
	gained = 0
end

--- Call this every few seconds, buying something doesn't count as a loss
const function Update()
	const now = os.clock()
	const honey = Honey.Value

	if not last_honey then
		last_sample = now
	else
		gained += math.max(honey - last_honey, 0)
	end
	last_honey = honey

	if now - last_sample >= SAMPLE_SECONDS then
		add_sample(now)
	end
end

const function Reset()
	table.clear(samples)
	last_honey = nil
	gained = 0
end

return {
	Samples = samples,
	Update = Update,
	Reset = Reset,
}
