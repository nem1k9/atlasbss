const State = require("@s/state")
const OnChange = require("@s/core/config").OnChange
const Report = require("@s/features/quests").Report

--- Prints what is left to do and why something isn't done automatically
const function check(xmas_only: boolean)
	const console = assert(State.Console)
	const counts = { Doing = 0, Disabled = 0, Manual = 0 }

	for _, quest in Report() do
		if xmas_only and not quest.Xmas then
			continue
		end

		counts[quest.Status] += 1
		const text = `{quest.Title}: {quest.Description} ({math.floor(quest.Progress * 100)}%)`

		if quest.Status == "Doing" then
			console.Log("[Auto]", text)
		elseif quest.Status == "Disabled" then
			console.Warn("[Disabled]", text, "-", quest.Reason or "")
		else
			console.Warn("[Manual]", text, "-", quest.Reason or "")
		end
	end

	const summary = `{counts.Doing} automatic, {counts.Disabled} disabled, {counts.Manual} manual`
	console.Log("Quest tasks left:", summary)

	const notify = State.Notify
	if notify then
		notify("Quests", `{summary}\nDetails are in the console`)
	end
end

OnChange("quest_check", function()
	check(false)
end)

OnChange("quest_xmas_check", function()
	check(true)
end)

return true
