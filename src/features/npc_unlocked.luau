const Types = require("@s/types")
const State = require("@s/state")
const Remotes = require("@s/remotes")

const npc_reqs: { [string]: { Bees: number?, Gate: string? }? } = {
	["Panda Bear"] = { Bees = 5 },
	["Science Bear"] = { Bees = 10 },
	["Dapper Bear"] = { Bees = 10, Gate = "Dapper Shop" },
	["Polar Bear"] = { Bees = 15 },
	["Honey Bee"] = { Bees = 15 },
	["Riley Bee"] = { Bees = 15, Gate = "Red HQ" },
	["Bucko Bee"] = { Gate = "Blue HQ" },
	Onett = { Bees = 30 },
	["Spirit Bear"] = { Bees = 35 },
}

--- If the quests of this npc can be reached
return function(name: string, data: Types.ClientStatCache): boolean
	const reqs = npc_reqs[name]
	if not reqs then
		return true
	end

	if reqs.Bees and State.Bees < reqs.Bees then
		return false
	end

	return not reqs.Gate or Remotes.IsGateOpen(reqs.Gate, data)
end
