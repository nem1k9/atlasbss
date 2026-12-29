const State = require("@s/state")
const OnChange = require("@s/core/config").OnChange

const PlanterRewards = require("@s/features/planters/rewards")
const FormatTime = require("@s/utils/format").FormatTime

OnChange("planters_rewards_print_timers", function()
	const console = assert(State.Console)
	const lines = {}

	for _, timer in PlanterRewards.GetTimers() do
		const reward = timer.Reward
		const days = timer.Left // 86400

		local status = if timer.Left > 0 then `{days}d {FormatTime(timer.Left % 86400)}` else "ready or unknown"
		if #reward.Fields > 1 and timer.Step > 0 then
			status ..= `, {timer.Step}/{#reward.Fields} fields done`
		end

		table.insert(lines, `{reward.Name} ({reward.Planter}): {status}`)
	end

	table.insert(lines, 1, "Monthly planter rewards:")
	console.Log(table.concat(lines, "\n"))
end)

return true
