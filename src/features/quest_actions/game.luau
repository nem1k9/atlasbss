const Types = require("@s/types")
const Remotes = require("@s/remotes")
const SecureCall = Remotes.SecureCall
const Movement = require("@s/movement")

const Services = require("@s/services")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const Player = Services.LocalPlayer
const WaitWhile = Services.WaitWhile

const State = require("@s/state")
const Context = State.Context
const StateConfig = require("@s/core/config").State

const HoneycombTools = ReplicatedStorage.HoneycombTools

export type QuestEggType = {
	DisplayName: string,
	PluralDisplayName: string,
	TreatValue: number?,
	AlwaysUse1: boolean?,
	DonatableToWindShrine: boolean?,
	RBCDisable: boolean?,
	PlayerActive: { Name: string, Cooldown: number? }?,
}

--- Stats that the quest actions need and that aren't in ClientStatCache's type
export type QuestStats = {
	Honey: number,
	Honeycomb: Types.Honeycomb,
	EquippedCollector: string,
	DiscoveredBees: unknown,
	PlaytimeAtLoad: number?,
	LoadTime: number?,
	OfflineProgressTime: number?,
	BlenderState: { Recipe: string, Count: number, StartTime: number }?,
	HiveCombos: { Active: unknown }?,
	WindShrine: { Donations: Types.CacheNumberMap }?,
	Totals: {
		EggUses: Types.CacheNumberMap,
		ToyUses: Types.CacheNumberMap,
		SharedJellyBeans: number?,
	},
}

const EggTypes = debug.getupvalue(require(ReplicatedStorage.EggTypes).Get, 1) :: { [string]: QuestEggType? }
const Event = Remotes.Event :: any

const function Stats(): QuestStats
	return Remotes.Cache() :: any
end

const function Owned(item: string): number
	return Remotes.Cache().Eggs[item] or 0
end

const function Stopped(): boolean
	return Context.Cancelled == true or not State.Active or not StateConfig.autofarm or State.Humanoid.Health <= 0
end

const function GoToHive(): boolean
	return Movement.Move(Player.SpawnPos.Value.Position, "Hive")
end

--- The same call and cache updates as the hive menu. Only works next to the hive
const function UseOnCell(cell: Types.HiveCell, item: string, quantity: number): boolean
	const left, ok, honeycomb, discovered, uses =
		Event.ConstructHiveCellFromEgg(cell.X, cell.Y, item, quantity, false, nil)

	if not ok then
		return false
	end

	const stats = Stats()
	if type(left) == "number" then
		Remotes.Cache().Eggs[item] = left
	end
	if type(honeycomb) == "table" then
		stats.Honeycomb = honeycomb
	end
	if type(discovered) == "table" then
		stats.DiscoveredBees = discovered
	end
	if type(uses) == "table" then
		stats.Totals.EggUses = uses
	end
	return true
end

--- Bond until the next level and the multiplier for treats
const function BondToLevel(cell: Types.HiveCell, item: string): (number?, number?)
	const bond, multiplier = Event.GetBondToLevel(cell.X, cell.Y, item)
	if type(bond) == "number" and type(multiplier) == "number" then
		return bond, multiplier
	end
	return nil, nil
end

const BeeTypes = require(ReplicatedStorage.BeeTypes) :: any
const function Likes(bee: string, item: string): boolean
	const def = SecureCall(BeeTypes.Get, HoneycombTools, BeeTypes, bee)
	const likes = def and def.Tastes and def.Tastes.Treats and def.Tastes.Treats.Likes
	return type(likes) == "table" and table.find(likes, item) ~= nil
end

const HiveCombos = require(ReplicatedStorage.HiveCombos) :: any
const function InHiveCombo(): (number, number) -> boolean
	const saved = Stats().HiveCombos
	const combos = SecureCall(HiveCombos.FromSaved, HoneycombTools, if saved then saved.Active else nil)

	return function(x: number, y: number): boolean
		return SecureCall(HiveCombos.FindAt, HoneycombTools, combos, x, y) ~= nil
	end
end

const AutoJellyTools = require(ReplicatedStorage.AutoJellyTools) :: any
const AUTO_JELLY = { "RollToLegendary", "RollToGifted", "RollToMythic", "RollToMutation", "RollToBeeType" }

--- With auto jelly one call can use every jelly
const function AutoJellyOn(): boolean
	const data = Remotes.Cache()
	for _, name in AUTO_JELLY do
		if (data.Settings :: any)[name] then
			return true
		end
	end

	const settings = SecureCall(AutoJellyTools.GetSettings, HoneycombTools, data)
	return SecureCall(AutoJellyTools.IsOn, HoneycombTools, settings) ~= false
end

const StatTools = Remotes.StatTools :: any
const function InChallenge(): boolean
	return StatTools.CheckIfRoboBearChallengeIsActive() == true
end

const function InChallengeRound(): boolean
	return StatTools.CheckIfRoboBearChallengeRoundIsRunning() == true
end

const ClientStatCache = require(ReplicatedStorage.ClientStatCache) :: any
--- The shop does this after buying, without it the new items may be missing
const function UpdateStats()
	SecureCall(ClientStatCache.Update, ReplicatedStorage.ClientStatTools, ClientStatCache)
end

--- Waits for the server to count something
const function WaitForIncrease(get: () -> number?, before: number, timeout: number): boolean
	return WaitWhile(function()
		return (get() or 0) <= before
	end, timeout)
end

const function GetToy(name: string): (Instance?, BasePart?)
	const toy = workspace.Toys:FindFirstChild(name)
	const platform = if toy then toy:FindFirstChild("Platform") else nil
	return toy, if platform and platform:IsA("BasePart") then platform else nil
end

return {
	Event = Event,
	EggTypes = EggTypes,
	Stats = Stats,
	Owned = Owned,
	Stopped = Stopped,

	GoToHive = GoToHive,
	UseOnCell = UseOnCell,
	BondToLevel = BondToLevel,
	Likes = Likes,
	InHiveCombo = InHiveCombo,

	AutoJellyOn = AutoJellyOn,
	InChallenge = InChallenge,
	InChallengeRound = InChallengeRound,

	UpdateStats = UpdateStats,
	WaitForIncrease = WaitForIncrease,
	GetToy = GetToy,
}
