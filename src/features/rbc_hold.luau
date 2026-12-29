-- What the other tasks need to know about the Robo Bear Challenge
const StateConfig = require("@s/core/config").State
const Remotes = require("@s/remotes")
const RBC = require("@s/features/rbc")

const BOOSTERS: { [string]: boolean? } = {
	["Field Booster"] = true,
	["Blue Field Booster"] = true,
	["Red Field Booster"] = true,
}

--- A timed round is running, and auto rbc plays it
const function InRound(): boolean
	const challenge = RBC.Active(Remotes.Cache())
	return StateConfig.rbc_enabled and challenge ~= nil and RBC.Running(challenge)
end

--- "Only Use ... During RBC", keeps the toy for the wanted round
const function HoldToy(name: string): boolean
	if not StateConfig.rbc_enabled then
		return false
	end

	local min_round: number
	if BOOSTERS[name] and StateConfig.rbc_boosters and StateConfig.rbc_booster_srbc then
		min_round = StateConfig.rbc_boosters_round
	elseif name == "Sticker Stack" and StateConfig.rbc_stacker and StateConfig.rbc_stacker_rbc then
		min_round = StateConfig.rbc_stacker_round
	else
		return false
	end

	const challenge = RBC.Active(Remotes.Cache())
	return not challenge or RBC.NextRound(challenge) < min_round
end

return {
	InRound = InRound,
	HoldToy = HoldToy,
}
