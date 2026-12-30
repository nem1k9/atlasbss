--Sends what Atlas does to the website in dashboard/, and does what was pressed there.
--Everything goes through normal requests, not every executor has websockets.

const State = require("@s/state")
const Config = require("@s/core/config")
const StateConfig = Config.State
const Tasks = require("@s/core/tasks")
const Title = require("@s/build_title")

const Core = require("@s/integrations/website/core")
const Report = require("@s/integrations/website/report")
const Menu = require("@s/integrations/dashboard/menu")
const GetUrl = require("@s/integrations").GetUrl

const Services = require("@s/services")
const Player = Services.LocalPlayer
const HttpService = Services.HttpService

const SLOW_SECONDS = 15
const SAMPLE_SECONDS = 60
const CHOICES_SECONDS = 30
const DEFAULT_SECONDS = 15
const MAX_RETRY_SECONDS = 300
const MAX_SAMPLES = 60
--other configs and other accounts on this device use the same key
const KEY_PATH = "atlas/_website_key.txt"

type Sample = { t: number, h: number, r: number, p: number, d: { [string]: unknown }? }
type Command = { id: string, type: string, setting: string, value: unknown }

const request_fn = request or http_request
const sections = Core.Sections(function(value)
	return HttpService:JSONEncode(value)
end)

local started = false
local current_key = ""
local saved_key = ""

local last_log = 0
local samples: { Sample } = {}
local replies: { any } = {}
const task_seconds: { [string]: number } = {}

local last_honey: number?
local last_pollen: number?
local gained, collected = 0, 0
local last_sample = 0
const detail = Core.Detail()
local last_tick = 0

--- Counts honey and what the time is spent on, call it every second
const function tick(now: number)
	const stats = Player.CoreStats
	const honey, pollen = stats.Honey.Value, stats.Pollen.Value
	const new_honey = if last_honey then math.max(honey - last_honey, 0) else 0
	if last_honey and last_pollen then
		--spending honey or converting pollen doesn't count as a loss
		gained += math.max(honey - last_honey, 0)
		collected += math.max(pollen - last_pollen, 0)
	else
		last_sample, last_tick = now, now
	end
	last_honey, last_pollen = honey, pollen

	const elapsed = math.min(now - last_tick, 5)
	last_tick = now
	if StateConfig.autofarm then
		const current = State.Task1
		const name = if current then current.Name else "set_field"
		task_seconds[name] = math.round(((task_seconds[name] or 0) + elapsed) * 10) / 10
	end

	const main, farm = State.Task1, State.Task2
	const converts = farm ~= nil and farm.Name == "convert"
	const gathers = StateConfig.autofarm and State.FieldName ~= nil and (main == nil or main.Name == "set_field")
	detail.Tick(now, if converts then "c" elseif gathers then "g" else "o", new_honey, State.FieldName, function()
		return if stats.Capacity.Value > 0 then pollen / stats.Capacity.Value else 0
	end, function()
		--it can break with an update of the game, the rest should not
		const ok, active = pcall(Report.ActiveBuffs)
		return if ok then active else {}
	end)

	const seconds = now - last_sample
	if seconds >= SAMPLE_SECONDS then
		table.insert(samples, {
			t = os.time(),
			h = Core.Number(honey) or 0,
			r = Core.Number(gained / seconds * 3600) or 0,
			p = Core.Number(collected / seconds * 3600) or 0,
			d = detail.Take(),
		})
		if #samples > MAX_SAMPLES then
			table.remove(samples, 1)
		end
		last_sample = now
		gained, collected = 0, 0
	end
end

const function run_command(command: Command)
	local status, message = "error", "This version of Atlas does not support that"
	--it can be turned off while the command is on its way
	if not StateConfig.website_control then
		message = "Allow Control is turned off in Atlas"
	elseif command.type == "set" then
		status, message = Menu.Set(command.setting, command.value)
	elseif command.type == "press" then
		status, message = Menu.Press(command.setting)
	end
	table.insert(replies, { id = command.id, status = status, message = message })
end

local menu_wanted = true
local last_slow, last_choices = -math.huge, -math.huge

--- Returns the answer, or the status of the failed request
const function push(): (any?, number?)
	const now = os.clock()
	const parts: { [string]: unknown } = { live = Report.Live(task_seconds) }
	if now - last_slow >= SLOW_SECONDS then
		last_slow = now
		for name, part in Report.Slow() do
			parts[name] = part
		end
		parts.info = { version = Title }
	end

	const logs, new_last_log = Report.Logs(last_log)
	const sample_count, reply_count = #samples, #replies
	const body: { [string]: unknown } = {
		id = tostring(Player.UserId),
		name = Report.GetPlayerName(),
		state = sections.Take(parts),
		logs = logs,
		samples = samples,
		replies = replies,
	}

	const control = StateConfig.website_control == true
	if control then
		body.control = true
		if now - last_choices >= CHOICES_SECONDS then
			last_choices = now
			menu_wanted = menu_wanted or Menu.HasNewChoices()
		end

		if menu_wanted then
			const described = Menu.Describe() :: any
			body.values = described.values
			described.values = nil
			body.menu = described
		else
			const values = Menu.TakeChanges()
			if next(values) then
				body.values = values
			end
		end
	end

	const ok, response = pcall(request_fn, {
		Method = "POST",
		Url = GetUrl("api/push", "website"),
		Headers = {
			["Content-Type"] = "application/json",
			["X-Dashboard-Key"] = current_key,
		},
		Body = HttpService:JSONEncode(body),
	})

	const status: number? = if ok and response then response.StatusCode else nil
	const decoded, answer = pcall(function()
		return HttpService:JSONDecode(response.Body)
	end)
	if status ~= 200 or not decoded or type(answer) ~= "table" then
		--the changes that were taken are lost, so the next one has the whole menu
		menu_wanted = true
		return nil, status
	end

	sections.Arrived()
	last_log = new_last_log
	samples = table.move(samples, sample_count + 1, #samples, 1, {})
	replies = table.move(replies, reply_count + 1, #replies, 1, {})
	menu_wanted = false
	return answer, nil
end

const function run()
	local delay = DEFAULT_SECONDS
	local next_push = 0
	local connected = false
	local told = false
	local denied = false

	--another website doesn't know anything yet
	sections.Forget()
	last_slow, menu_wanted = -math.huge, true

	while State.Active and not denied do
		const now = os.clock()
		tick(now)

		if now >= next_push then
			const console = assert(State.Console)
			const ok, answer, status = pcall(push)

			if ok and answer then
				if not connected then
					connected = true
					console.Log("Connected to the website")
				end
				told = false
				const key = current_key
				if key ~= saved_key then
					saved_key = key
					pcall(function()
						-- stylua: ignore
						if not isfolder("atlas") then makefolder("atlas") end
						writefile(KEY_PATH, key)
					end)
				end
				delay = math.clamp(Core.Number(answer.next) or DEFAULT_SECONDS, 2, 60)

				if answer.full then
					sections.Forget()
					last_slow = -math.huge
				end
				if answer.menu or not StateConfig.website_control then
					menu_wanted = true
				end

				const commands = if type(answer.commands) == "table" then answer.commands else {}
				for _, command in commands do
					run_command(command)
				end
				if #commands > 0 or answer.full or answer.menu then
					delay = 1
				end
			elseif ok and status == 401 then
				--trying again doesn't help, a new key starts it again
				denied = true
				const notify = assert(State.Notify)
				notify("Website", "The API key is wrong or old. Copy it from the website again.", { Type = "error" })
			else
				--it keeps trying, the same error again would only hide the other lines
				if not told then
					told = true
					const reason = if not ok then answer elseif status then `error {status}` else "no connection"
					console.Warn("Website doesn't answer, still trying:", reason)
				end
				connected = false
				delay = math.min(math.max(delay, DEFAULT_SECONDS) * 2, MAX_RETRY_SECONDS)
			end
			next_push = os.clock() + delay
		end
		task.wait(1)
	end
end

const function get_key(): string
	return string.match(tostring(StateConfig.website_key or ""), "^%s*(.-)%s*$") or ""
end

const function refresh()
	const key = if StateConfig.website then get_key() else ""
	if key == current_key or not State.Active then
		return
	end

	Tasks.Cancel("website")
	current_key = ""
	if not StateConfig.website then
		return
	elseif not Core.IsKey(key) then
		const notify = assert(State.Notify)
		if key == "" then
			notify("Website", "Sign in on the website and paste your API key here", { Type = "warning" })
		else
			notify("Website", "That is not an API key. Copy it from the website.", { Type = "error" })
		end
		return
	end

	current_key = key
	Tasks.Add("website", run)
end

--- A config without a key gets the one that worked the last time
const function use_saved_key()
	if not StateConfig.website or get_key() ~= "" then
		return
	end
	const ok, key = pcall(function()
		return if isfile(KEY_PATH) then readfile(KEY_PATH) else ""
	end)
	if ok and Core.IsKey(key) then
		saved_key = key
		Config.Set("website_key", key)
	end
end

--- Connects or disconnects, depending on the config.
const function Connect()
	--deferred because loading a config can turn it off and on again
	if started then
		task.defer(refresh)
	end
end

--- For the switch, clearing the key by hand should not bring it back
const function Toggle()
	if started then
		task.defer(function()
			use_saved_key()
			refresh()
		end)
	end
end

--- The dashboard has to load the menu before this
const function Start()
	started = true
	Toggle()
end

const function CopyLink()
	const notify = assert(State.Notify)
	setclipboard(GetUrl("", "website"))
	notify("Website", "Copied the address. Sign in there and copy your API key.")
end

return {
	Start = Start,
	Connect = Connect,
	Toggle = Toggle,
	CopyLink = CopyLink,
}
