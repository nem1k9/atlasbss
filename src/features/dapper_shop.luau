const Types = require("@s/types")
const State = require("@s/state")
const Context = State.Context
const StateConfig = require("@s/core/config").State

const Remotes = require("@s/remotes")
const Core = require("@s/features/toys_core")

const Services = require("@s/services")
const Player = Services.LocalPlayer
const WaitWhile = Services.WaitWhile

const Offers = (require(Services.ReplicatedStorage.ShopTools.CyclingShopTools) :: any).Cache

--offers bought in this session, the counts from the server come a bit later
const bought: { [string]: number? } = {}

--- With no space the game sends it to the inbox, which deletes beequips when it's full or after 2 days
const function has_space(data: Types.ClientStatCache): boolean
	const beequips = data.Beequips
	return #beequips.Case < (beequips.CaseSize or 0) or #beequips.Storage < (beequips.StorageSize or 0)
end

local warned = false

const function find_offer(data: Types.ClientStatCache): (string?, string?, any)
	if next(StateConfig.buy_beequips) == nil then
		return nil, nil, nil
	end

	if not has_space(data) then
		if not warned then
			warned = true
			assert(State.Console).Warn("No space in the beequip case or storage, not buying beequips")
		end
		return nil, nil, nil
	end
	warned = false

	const now = workspace:GetServerTimeNow()
	const function owned(category: string, name: string?): number?
		if category == "Honey" then
			return Player.CoreStats.Honey.Value
		elseif category == "Eggs" and name then
			return data.Eggs[name] or 0
		end
		return nil
	end

	for slot = 1, StateConfig.dapper_slots do
		const bundle = `Dapper Bundle {slot}`
		const offer = Offers[bundle]
		const name = Core.WantedOffer(offer, StateConfig.buy_beequips, now, owned)

		if
			name
			and (not bought[bundle] or bought[bundle] ~= offer.Version)
			and (not offer.Requirements or Remotes.StatTools.CheckReqs(data, offer.Requirements))
		then
			return bundle, name, offer
		end
	end
	return nil, nil, nil
end

const function GetCooldown(data: Types.ClientStatCache): number
	return if find_offer(data) then 0 else 60
end

--- Buys every wanted beequip. Has to be in the shop
const function Buy(): boolean
	const console = assert(State.Console)

	while not Context.Cancelled do
		const bundle, name, offer = find_offer(Remotes.Cache())
		if not bundle then
			return true
		end

		console.Status(nil, "Buying", name)
		--the same data the shop menu sends
		const success = Remotes.Event.ItemPackageEvent("Purchase", {
			Category = "Bundle",
			Type = bundle,
			Amount = 1,
		})

		if not success then
			console.Warn("Failed to buy", name)
			return false
		end

		bought[bundle] = offer.Version
		console.Log("Bought", name, "from Dapper Bear")

		WaitWhile(function()
			return not Context.Cancelled
		end, 1)
	end
	return false
end

return {
	GetCooldown = GetCooldown,
	Buy = Buy,
}
