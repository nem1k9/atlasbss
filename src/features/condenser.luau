const Types = require("@s/types")
const State = require("@s/state")
const Context = State.Context
const StateConfig = require("@s/core/config").State

const Remotes = require("@s/remotes")
const Core = require("@s/features/toys_core")

const Services = require("@s/services")
const WaitWhile = Services.WaitWhile
const Condenser = require(Services.ReplicatedStorage.LocalNectarCondenser) :: any

--the menu doesn't allow more than this
const MAX_VIALS = 10

const function find_nectar(data: Types.ClientStatCache): string?
	const now = workspace:GetServerTimeNow()
	return Core.CondenseNectar(StateConfig.condenser_nectars, function(nectar)
		const tile = Remotes.GetBuffTile(`{nectar} Nectar`)
		return if tile then tile.TimerStart + tile.TimerDur - now else 0
	end, function(nectar)
		return data.Eggs[`{nectar}Vial`] or 0
	end, Condenser.NECTAR_COST, MAX_VIALS)
end

const function GetCooldown(data: Types.ClientStatCache): number
	return if find_nectar(data) then 0 else 60
end

--- Makes a vial from every selected nectar with enough time. Has to be at the condenser
const function Condense(): boolean
	const console = assert(State.Console)

	while not Context.Cancelled do
		const nectar = find_nectar(Remotes.Cache())
		if not nectar then
			return true
		end

		const key = `{nectar}Vial`
		const before = Remotes.Cache().Eggs[key] or 0

		console.Status(nil, "Condensing", nectar, "Nectar")
		Remotes.Event.NectarCondenser(nectar)

		const made = WaitWhile(function()
			return not Context.Cancelled and (Remotes.Cache().Eggs[key] or 0) <= before
		end, 8)

		if Context.Cancelled then
			return false
		elseif not made then
			console.Warn("The condenser did not make a", nectar, "Vial")
			return false
		end

		console.Log("Condensed 12 hours of", nectar, "Nectar into a vial")
		WaitWhile(function()
			return not Context.Cancelled
		end, Condenser.USE_COOLDOWN + 1)
	end
	return false
end

return {
	GetCooldown = GetCooldown,
	Condense = Condense,
}
