const Manager = require("@s/core/manager")
const Config = require("@s/core/config")
const StateConfig = Config.State

const State = require("@s/state")
const Progression = require("@s/features/progression")
const Extras = require("@s/features/progression_extras")
const Backoff = require("@s/features/quest_actions/core").Backoff

const CHECK_INTERVAL = 5
--farming between two things that walk somewhere
const REST_SECONDS = 20
--items or settings can change while it waits
const RECHECK_SECONDS = 60

local next_check, next_extra = 0, 0
const retry_at: { [string]: number? } = {}
const failures: { [string]: number? } = {}

const function failed(id: string, reason: string?)
	const times = (failures[id] or 0) + 1
	const seconds = Backoff(times)
	failures[id] = times
	retry_at[id] = os.clock() + seconds
	if reason then
		assert(State.Console).Warn(`Auto Progression failed, trying again in {seconds}s: {reason}`)
	end
end

--- An error would stop every task after this one
const function try<T>(id: string, fn: () -> T): T?
	const identity = getthreadidentity()
	const ok, result = pcall(fn)
	setthreadidentity(identity)
	if ok then
		return result
	end
	failed(id, tostring(result))
	return nil
end

const function buy_next(): boolean
	const target = Progression.Next()
	if not target or not target.Ready then
		return false
	end
	Progression.Buy(target.Step)
	return true
end

const function run_extras(context: any): boolean
	const now = os.clock()
	if now < next_extra then
		return false
	end

	for _, extra in Extras do
		const id = extra.Setting
		if Config.Values[id] ~= true or now < (retry_at[id] or 0) then
			continue
		end

		const wait = try(id, extra.Wait)
		if not wait then
			continue
		elseif wait > 0 then
			retry_at[id] = now + math.min(wait, RECHECK_SECONDS)
			continue
		end

		const ok = try(id, extra.Run)
		if ok then
			failures[id] = nil
		elseif ok == false and not context.Cancelled then
			failed(id)
		end
		next_extra = os.clock() + REST_SECONDS
		return true
	end
	return false
end

Manager.Add("progression", function(context)
	if os.clock() < next_check then
		return true
	end
	next_check = os.clock() + CHECK_INTERVAL

	if StateConfig.prog and try("prog", buy_next) then
		next_check = 0
		return false
	end
	return not run_extras(context)
end, nil, { "Passive" })

const function refresh()
	next_check, next_extra = 0, 0
	table.clear(retry_at)
	table.clear(failures)

	local enabled = StateConfig.prog
	for _, extra in Extras do
		enabled = enabled or Config.Values[extra.Setting] == true
	end
	Manager.Cancel("progression", enabled, State.Task1, "Cancelled", true)
end

refresh()
for _, id in { "prog", "prog_route", "prog_custom", "prog_keep", "prog_skip_slots", "prog_hive_target" } do
	Config.Subscribe(id, refresh)
end
for _, extra in Extras do
	Config.Subscribe(extra.Setting, refresh)
end

return nil
