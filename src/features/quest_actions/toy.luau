const Types = require("@s/types")
const State = require("@s/state")
const Remotes = require("@s/remotes")
const Movement = require("@s/movement")
const Walk = require("@s/movement/walk")
const UseToy = require("@s/movement/pathfinding/paths/toys")
const Toys = require("@s/features/toys")

const Services = require("@s/services")
const Player = Services.LocalPlayer
const WaitWhile = Services.WaitWhile

const Core = require("@s/features/quest_actions/core")
const Game = require("@s/features/quest_actions/game")

--farming continues between the visits
const MAX_LAUNCHES = 3
const MAX_TICKETS = 10

--they only move the player, some don't have a cooldown so DoToy can't use them
const LAUNCHERS: { [string]: boolean? } = {
	["Red Cannon"] = true,
	["Blue Cannon"] = true,
	["Yellow Cannon"] = true,
	Slingshot = true,
	["Red Portal"] = true,
	["Blue Portal"] = true,
}

--menus that stop the player, or things that someone has to decide
const BLOCKED: { [string]: boolean? } = {
	Blender = true,
	["Beesmas Tree"] = true,
	["Beequip Storage"] = true,
	["Sticker Stack"] = true,
	["Sticker Printer"] = true,
	["Dapper Shop"] = true,
	["Nectar Condenser"] = true,
	["Ant Challenge"] = true,
	["Robo Party Cake"] = true,
	Snowbear = true,
}

const function count_uses(name: string): number
	return Game.Stats().Totals.ToyUses[name] or 0
end

--- Honey is fine, tickets only a few, other items never (100 moon charms for an amulet)
const function cost_allowed(toy: Instance): boolean
	const category = toy:FindFirstChild("CostCategory")
	const kind = toy:FindFirstChild("CostType")
	const amount = toy:FindFirstChild("CostAmount")

	if kind and kind:IsA("StringValue") then
		return kind.Value == "Ticket"
			and amount ~= nil
			and amount:IsA("ValueBase")
			and (amount :: any).Value <= MAX_TICKETS
	end
	return not (category and category:IsA("StringValue"))
end

const function Wait(quest: Types.ActionQuest, data: Types.ClientStatCache): number
	const name = quest.Toy
	if not name or BLOCKED[name] or string.find(name, "Amulet", 1, true) or Core.Remaining(quest) < 1 then
		return 60
	end

	const toy, platform = Game.GetToy(name)
	if not toy or not platform or not cost_allowed(toy) then
		return 60
	end

	if LAUNCHERS[name] then
		--the cooldown of a cannon is over before the player is there
		const last = data.ToyTimes[name]
		if last and workspace:GetServerTimeNow() - last < 5 then
			return 0
		end

		const _, color = Remotes.Button("Toys", true, Player, toy)
		return if color == "Red" then 60 else 0
	end

	return Toys.GetCooldown(name, toy, data)
end

const function launch(name: string, toy: Instance, platform: BasePart, times: number): boolean
	const console = assert(State.Console)

	for i = 1, times do
		console.Status(true, `Auto Quest: Using {name} ({i}/{times})`)

		if not Movement.Move(platform.Position, name) then
			return i > 1
		end

		WaitWhile(function()
			const _, color = Remotes.Button("Toys", true, Player, toy)
			return color == "Red" and not Game.Stopped()
		end, 6)

		if Game.Stopped() or not UseToy(name) then
			return i > 1
		end

		Walk.WaitUntilLanded(State.Character, State.Humanoid)
		if Game.Stopped() then
			return true
		end
	end
	return true
end

const function Run(quest: Types.ActionQuest): Types.QuestActionResult
	const name = assert(quest.Toy)
	const toy, platform = Game.GetToy(name)
	if not toy or not platform then
		return "failed"
	end

	const before = count_uses(name)
	if LAUNCHERS[name] then
		if not launch(name, toy, platform, math.min(Core.Remaining(quest), MAX_LAUNCHES)) then
			return if Game.Stopped() then "cancelled" else "failed"
		end
	else
		--it also returns false for a failed walk
		Toys.DoToy(name, { Instance = toy, Position = platform.Position })
	end

	if Game.Stopped() then
		return "cancelled"
	end

	return if Game.WaitForIncrease(function()
			return count_uses(name)
		end, before, 3)
		then "ok"
		else "failed"
end

return {
	Moves = true,
	Wait = Wait,
	Run = Run,
}
