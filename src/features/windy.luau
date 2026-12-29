const UserId = require("@s/services").LocalPlayer.UserId

--not .json, those are listed as configs
const PATH = `atlas/_windy_{UserId}.txt`
const DAY_SECONDS = 24 * 60 * 60

local day = 0
local daily = 0
local total = 0

const function today(): number
	return workspace:GetServerTimeNow() // DAY_SECONDS
end

const function load_saved()
	const ok, contents = pcall(function(): string?
		return if isfile(PATH) then readfile(PATH) else nil
	end)

	if ok and contents then
		const saved_day, saved_kills = string.match(contents, "^(%d+) (%d+)$")
		day = tonumber(saved_day) or 0
		daily = tonumber(saved_kills) or 0
	end
end

--- Kills since midnight UTC. Only the ones Atlas saw are counted
const function DailyKills(): number
	return if day == today() then daily else 0
end

--- Kills since Atlas was loaded
const function Kills(): number
	return total
end

const function RecordKill(amount: number)
	daily = DailyKills() + amount
	day = today()
	total += amount

	const ok, err = pcall(function()
		-- stylua: ignore
		if not isfolder("atlas") then makefolder("atlas") end
		writefile(PATH, `{day} {daily}`)
	end)

	if not ok then
		warn("Failed to save Windy Bee kills:", err)
	end
end

load_saved()

return {
	Kills = Kills,
	DailyKills = DailyKills,
	RecordKill = RecordKill,
}
