const State = require("@s/state")
const StateConfig = require("@s/core/config").State
const Tasks = require("@s/core/tasks")
const Listeners = require("@s/core/listeners")

const Transport = require("@s/integrations/webhook_transport")
const Payload = require("@s/integrations/webhook_payload")
const Report = require("@s/integrations/webhook_report")
const GetUrl = require("@s/integrations").GetUrl

const HoneyHistory = require("@s/features/honey_history")
const IsDisconnected = require("@s/features/rejoin").IsDisconnected
const DrawChart = require("@s/utils/line_chart")
const Format = require("@s/utils/format")

const Services = require("@s/services")
const HttpService = Services.HttpService
const GuiService = Services.GuiService

const request_fn = request or http_request

const POLL_SECONDS = 5
const TEST_COOLDOWN = 5
const GRAPH_FILE = "honey.png"
--more points than this can't be seen in the image
const GRAPH_POINTS = 180

local last_test = -math.huge
local disconnect_sent = false

const function notify(title: string, message: string, success: boolean)
	const handler = State.Notify
	if handler then
		handler(title, message, { Type = if success then "success" else "error" })
	end
end

const function send_report(is_test: boolean): (boolean, string?, number?)
	const payload, sent = Report.Create(GetUrl("icon.png"), is_test)
	const ok, err, status = Transport.Send(request_fn, StateConfig.webhook_url, HttpService:JSONEncode(payload))

	if ok and not is_test then
		sent()
	end
	return ok, err, status
end

--- An empty graph URL uses the other webhook
const function get_graph_url(): string
	const url = StateConfig.webhook_graph_url
	return if string.find(url, "%S") then url else StateConfig.webhook_url
end

const function get_points(): { number }
	const samples = HoneyHistory.Samples
	const size = math.ceil(#samples / GRAPH_POINTS)
	const points = {}

	for start = 1, #samples, math.max(size, 1) do
		local total, count = 0, 0
		for index = start, math.min(start + size - 1, #samples) do
			total += samples[index].Rate
			count += 1
		end
		table.insert(points, total / count)
	end
	return points
end

const function send_graph(is_test: boolean): (boolean, string?, number?)
	const samples = HoneyHistory.Samples
	const points = get_points()

	local total, best = 0, 0
	for _, sample in samples do
		total += sample.Rate
		best = math.max(best, sample.Rate)
	end

	const embed: { [string]: any } = {
		title = if is_test then "Honey Graph Test" else "Honey per Hour",
		description = if #samples == 0 then "There is no data yet, the first point comes after a minute." else nil,
		color = 0xE5A93B,
		fields = {
			{ name = "Player", value = Report.GetPlayerName(), inline = true },
			{ name = "Average", value = Format.FormatNum(total / math.max(#samples, 1)), inline = true },
			{ name = "Best", value = Format.FormatNum(best), inline = true },
		},
		image = { url = `attachment://{GRAPH_FILE}` },
		timestamp = DateTime.now():ToIsoDate(),
	}

	const payload = {
		username = "Atlas BSS",
		avatar_url = GetUrl("icon.png"),
		allowed_mentions = { parse = {} },
		embeds = { embed },
	}

	const first = if samples[1] then samples[1].Time else os.time()
	const image = DrawChart(if #points > 0 then points else { 0 }, Format.FormatNum, {
		os.date("%H:%M", first) :: string,
		os.date("%H:%M") :: string,
	})

	const url = get_graph_url()
	const body, content_type = Transport.WithImage(HttpService:JSONEncode(payload), GRAPH_FILE, image)
	const ok, err, status = Transport.Send(request_fn, url, body, content_type)

	--some executors can't send files, the numbers still work
	if ok or status ~= 400 and status ~= nil then
		return ok, err, status
	end

	embed.image = nil
	return Transport.Send(request_fn, url, HttpService:JSONEncode(payload))
end

--- Sends it every interval. Stops if the webhook doesn't exist anymore
const function run(title: string, enabled: () -> boolean, poll: () -> (), send: () -> (boolean, string?, number?))
	local last = os.clock()

	while State.Active and enabled() do
		task.wait(POLL_SECONDS)
		poll()

		if os.clock() - last < math.clamp(StateConfig.webhook_interval, 1, 60) * 60 or IsDisconnected(true) then
			continue
		end
		last = os.clock()

		const ok, err, status = send()
		if not ok then
			const console = State.Console
			if console then
				console.Warn(`{title}:`, err)
			end

			if Transport.IsPermanent(status) then
				notify(`{title} stopped`, `{err} Check the URL and enable it again.`, false)
				return
			end
		end
	end
end

const function check_disconnect()
	if disconnect_sent or not StateConfig.webhook or not StateConfig.webhook_disconnect or not IsDisconnected(true) then
		return
	end
	disconnect_sent = true

	const ok, reason = pcall(function()
		return (GuiService :: any):GetErrorMessage()
	end)

	const payload = Payload.Disconnect(
		Report.GetPlayerName(),
		if ok and type(reason) == "string" then reason else "",
		StateConfig.webhook_disconnect_id,
		GetUrl("icon.png"),
		DateTime.now():ToIsoDate()
	)

	--the internet can be gone for a while
	Tasks.Add("webhook_disconnect", function()
		for attempt = 1, 5 do
			const sent, _, status = Transport.Send(request_fn, StateConfig.webhook_url, HttpService:JSONEncode(payload))
			if sent or Transport.IsPermanent(status) then
				return
			end
			task.wait(attempt * 10)
		end
	end)
end

const function Refresh()
	Tasks.Cancel("webhook")
	Listeners.Disconnect("webhook_disconnect")

	if not State.Active or not State.Notify or not StateConfig.webhook then
		return
	end

	if not Transport.ValidateUrl(StateConfig.webhook_url) then
		notify("Webhook", Transport.INVALID_URL, false)
		return
	end

	if StateConfig.webhook_disconnect then
		Listeners.Add("webhook_disconnect", GuiService.ErrorMessageChanged:Connect(check_disconnect))
	end

	Tasks.Add("webhook", function()
		Report.Reset()

		run(
			"Webhook",
			function()
				return StateConfig.webhook
			end,
			Report.UpdateQuests,
			function()
				return send_report(false)
			end
		)
	end)
end

const function RefreshGraph()
	Tasks.Cancel("webhook_graph")

	if not State.Active or not State.Notify or not StateConfig.webhook_graph then
		return
	end

	if not Transport.ValidateUrl(get_graph_url()) then
		notify("Webhook Graph", Transport.INVALID_URL, false)
		return
	end

	Tasks.Add("webhook_graph", function()
		run(
			"Webhook Graph",
			function()
				return StateConfig.webhook_graph
			end,
			HoneyHistory.Update,
			function()
				return send_graph(false)
			end
		)
	end)
end

const function test(title: string, send: (boolean) -> (boolean, string?, number?))
	if not State.Active or not State.Notify or Tasks.Get("webhook_test") then
		return
	end

	const now = os.clock()
	if now - last_test < TEST_COOLDOWN then
		notify(title, "Please wait before sending another test.", false)
		return
	end
	last_test = now

	Tasks.Add("webhook_test", function()
		const ok, err = send(true)
		if State.Active then
			notify(title, if ok then "Test message sent." else err or "Webhook request failed.", ok)
		end
	end)
end

return {
	Refresh = Refresh,
	RefreshGraph = RefreshGraph,

	Test = function()
		test("Webhook Test", send_report)
	end,
	TestGraph = function()
		test("Webhook Graph Test", send_graph)
	end,
}
