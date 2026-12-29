const State = require("@s/state")
const StateConfig = require("@s/core/config").Values

const Remotes = require("@s/remotes")
const Services = require("@s/services")
const ReplicatedStorage = Services.ReplicatedStorage
const Player = Services.LocalPlayer

const Core = require("@s/features/amulet_core")
const Groups = require("@s/utils/constants/amulets")

const PopUpModule = ReplicatedStorage.Gui.RewardsPopUp
const PopUp = require(PopUpModule) :: any
const Amulets = require(ReplicatedStorage.Amulets) :: any

const TIER_NAMES = { "Bronze ", "Silver ", "Gold ", "Diamond ", "Supreme " }

type Amulet = {
	Type: string,
	Category: string,
	Mods: { Core.AmuletMod },
}

const ranges_cache: { [string]: { [string]: number }? } = {}

const function get_ranges(title: string, tiers: boolean): { [string]: number }
	const cached = ranges_cache[title]
	if cached then
		return cached
	end

	const definitions = {}
	for _, tier in if tiers then TIER_NAMES else { "" } do
		const def = Amulets.GetTypeDef(tier .. title)
		if def then
			table.insert(definitions, def.Mods)
		end
	end

	const ranges = Core.Ranges(definitions)
	ranges_cache[title] = ranges
	return ranges
end

--the game keeps the offered amulet in a local variable until it is answered
const function get_pending(): (Amulet?, number?)
	for index, value in debug.getupvalues(PopUp.Show) :: { [number]: any } do
		if
			type(value) == "table"
			and rawget(value, "Category") == "Amulet"
			and type(rawget(value, "Mods")) == "table"
		then
			return value, index
		end
	end
	return nil, nil
end

--- True while the game asks about an amulet.
const function IsOpen(): boolean
	const gui = Player.PlayerGui:FindFirstChild("ScreenGui")
	const frame = if gui then gui:FindFirstChild("RewardsPopUp") else nil
	return frame ~= nil and frame:IsA("GuiObject") and frame.Visible and get_pending() ~= nil
end

--- Answers the offer if the settings say what to do with it; false when it is left to the player.
const function Answer(): boolean
	const pending, index = get_pending()
	if not pending or not index then
		return false
	end

	const kind = pending.Type
	const group = Amulets.GetGroup(kind)
	for _, data in Groups do
		if data.Group ~= group then
			continue
		end

		const keep_old = StateConfig[data.Prefix .. "_old"] == true
		if not keep_old and StateConfig[data.Prefix] ~= true then
			return false
		end

		const owned = (Remotes.Cache() :: any).Amulets
		const old = if owned then owned[group] else nil
		local take = false

		if not keep_old then
			const wanted = StateConfig[data.Prefix .. "_stats"]
			take = Core.ShouldTake(kind, pending.Mods, if old then old.Mods else nil, {
				Wanted = if type(wanted) == "table" then wanted else {},
				MinWanted = tonumber(StateConfig[data.Prefix .. "_min_stats"]) or 1,
				MinTier = tonumber(StateConfig[data.Prefix .. "_min_tier"]) or 1,
			}, get_ranges(data.Title, data.Tiers))
		end

		--same calls as the two buttons of the game
		const text = Remotes.SecureCall(Amulets.ModsDescription, PopUpModule, pending)
		pcall(debug.setupvalue, PopUp.Show, index, nil)
		if take then
			(Remotes.Event :: any).ClientAcceptAmulet(group, kind, text)
		else
			(Remotes.Event :: any).ClientRejectAmulet(group, kind)
		end
		Remotes.SecureCall(PopUp.Close, PopUpModule)

		const console = assert(State.Console)
		const stats = string.gsub(string.gsub(tostring(text), "^\n", ""), "\n", ", ")
		console.Log(if take then "Took the new" else "Kept the old amulet instead of the", kind, `({stats})`)
		return true
	end
	return false
end

return {
	IsOpen = IsOpen,
	Answer = Answer,
}
