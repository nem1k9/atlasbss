const State = require("@s/state")
const Config = require("@s/core/config")
const OnChange = Config.OnChange
const Player = require("@s/services").LocalPlayer

const GetUrl = require("@s/integrations").GetUrl
const Dashboard = require("@s/integrations/dashboard")
const Webhook = require("@s/integrations/webhook")
const Website = require("@s/integrations/website")

--the last ones start counting from when they are enabled
for _, id in
	{
		"webhook",
		"webhook_url",
		"webhook_disconnect",
		"webhook_quest_done",
		"webhook_stickers",
		"webhook_beequips",
	}
do
	OnChange(id, Webhook.Refresh)
end
Config.Subscribe("webhook_url", Webhook.RefreshGraph)

OnChange("webhook_graph", Webhook.RefreshGraph)
OnChange("webhook_graph_url", Webhook.RefreshGraph)

OnChange("webhook_test", Webhook.Test)
OnChange("webhook_graph_test", Webhook.TestGraph)

const function connect_website()
	Dashboard.Connect()
	Website.Connect()
end
OnChange("website", connect_website)
OnChange("website_key", connect_website)
OnChange("website_copy", Website.CopyLink)
OnChange("website_new_key", Website.NewKey)

OnChange("dashboard", Dashboard.Connect)
OnChange("dashboard_key", Dashboard.Connect)

OnChange("dashboard_copy", function()
	const notify = assert(State.Notify)
	setclipboard(GetUrl(`account/{Player.UserId}`, "dashboard"))
	notify("Dashboard", "Copied the link!")
end)

return function()
	Webhook.Refresh()
	Webhook.RefreshGraph()
end
