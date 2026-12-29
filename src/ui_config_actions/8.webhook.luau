const State = require("@s/state")
const OnChange = require("@s/core/config").OnChange
const Player = require("@s/services").LocalPlayer

const GetUrl = require("@s/integrations").GetUrl
const Dashboard = require("@s/integrations/dashboard")
const Webhook = require("@s/integrations/webhook")

OnChange("webhook", Webhook.Refresh)
OnChange("webhook_url", Webhook.Refresh)
OnChange("webhook_interval", Webhook.Refresh)
OnChange("webhook_quest_done", Webhook.Refresh)
OnChange("webhook_test", Webhook.Test)

OnChange("dashboard", Dashboard.Connect)
OnChange("dashboard_key", Dashboard.Connect)

OnChange("dashboard_copy", function()
	const notify = assert(State.Notify)
	setclipboard(GetUrl(`account/{Player.UserId}`, "dashboard"))
	notify("Dashboard", "Copied the link!")
end)

return Webhook.Refresh
