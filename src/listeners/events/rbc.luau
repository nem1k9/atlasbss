const Context = require("@s/state").Context
const Listeners = require("@s/core/listeners")
const RBC = require("@s/features/rbc")
const StateConfig = require("@s/core/config").State
const CancelTask1 = require("@s/core/manager").CancelTask1
const Events = require("@s/remotes").Events

--always connected, so auto rbc can be enabled while a menu is open

const function open_menu(phase: "quest" | "bee" | "upgrade" | "end", options: { any }?, max_rerolls: number?)
	RBC.SetPhase(phase, options, max_rerolls, os.clock())
	if StateConfig.rbc_enabled then
		CancelTask1("rbc")
	end
end

const function cancel()
	if StateConfig.rbc_enabled then
		Context.Cancelled = true
	end
end

Listeners.Add(
	"rbc_quest",
	Events.RoboBearQuestSelect.OnClientEvent:Connect(function(options: { any }?, max_rerolls: number?)
		open_menu("quest", options, max_rerolls)
	end)
)

Listeners.Add(
	"rbc_bee",
	Events.RoboBearBeeSelect.OnClientEvent:Connect(function(options: { any }?)
		open_menu("bee", options)
	end)
)

Listeners.Add(
	"rbc_upgrade",
	Events.RoboBearUpgradeSelect.OnClientEvent:Connect(function(options: { any }?)
		open_menu("upgrade", options)
	end)
)

Listeners.Add(
	"rbc_start",
	Events.RoboBearRoundStart.OnClientEvent:Connect(function(_log: unknown, start: number?)
		RBC.Reset()
		RBC.State.RoundStart = if type(start) == "number" then start else workspace.ServerTime.Value
		cancel()
	end)
)

Listeners.Add(
	"rbc_end",
	Events.RoboBearRoundEnd.OnClientEvent:Connect(function()
		RBC.Reset()
		cancel()
	end)
)

Listeners.Add(
	"rbc_challenge_end",
	Events.RoboBearChallengeEnd.OnClientEvent:Connect(function()
		RBC.Reset()
		open_menu("end")
		cancel()
	end)
)

return nil
