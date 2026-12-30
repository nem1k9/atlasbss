const State = require("@s/state")
const OnChange = require("@s/core/config").OnChange
const WindShrine = require("@s/features/wind_shrine")
const BeequipsToggle = require("@s/listeners/functions/beequips")
const WaxPredictorToggle = require("@s/listeners/functions/wax_predictor")
const Progression = require("@s/features/progression")
const ProgressionCore = require("@s/features/progression_core")
const Items = require("@s/utils/constants/progression").Items :: { [string]: any }
const TurnOnAll = require("@s/features/unlocks").TurnOnAll

OnChange("windshrine_check_favour", WindShrine.CheckFavour)

OnChange("bq_real_pot", BeequipsToggle)
OnChange("bq_wax_predictor", WaxPredictorToggle)

OnChange("unlocks_all", function()
	const names = TurnOnAll()
	const notify = assert(State.Notify)
	notify("Auto Turn On", if names[1] then `Turned on: {table.concat(names, ", ")}` else "Everything is on already")
end)

OnChange("prog_copy", function()
	setclipboard((Progression.GetRoute()))
	const notify = assert(State.Notify)
	notify("Auto Progression", "Copied the route")
end)

OnChange("prog_custom", function(value)
	const _, unknown = ProgressionCore.ParseRoute(tostring(value or ""), Items)
	if unknown[1] then
		const notify = assert(State.Notify)
		notify("Auto Progression", `Not in any shop: {table.concat(unknown, ", ")}`, { Type = "error" })
	end
end)

OnChange("prog_keep", function(value)
	if not ProgressionCore.ParseHoney(tostring(value or "")) then
		const notify = assert(State.Notify)
		notify("Auto Progression", "Honey To Keep has to look like 500B or 1.5T, nothing is bought until then", { Type = "error" })
	end
end)

return true
