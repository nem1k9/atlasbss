const Config = require("@s/core/config")
const State = require("@s/state")
const Listeners = require("@s/core/listeners")
const CogAmulet = require("@s/features/cog_amulet")

const Remotes = require("@s/remotes")
const Services = require("@s/services")
const ReplicatedStorage = Services.ReplicatedStorage
const ScreenGui = Services.LocalPlayer.PlayerGui.ScreenGui

const Amulets = ReplicatedStorage.Amulets
const PopUp = ReplicatedStorage.Gui.RewardsPopUp

--the game's buttons do nothing for the first half second
const ANSWER_DELAY = 1

const function find_cog(rewards: unknown): CogAmulet.Amulet?
	if type(rewards) ~= "table" then
		return nil
	end

	for _, reward: any in rewards :: { any } do
		if
			type(reward) == "table"
			and reward.Category == "Amulet"
			and type(reward.Type) == "string"
			and type(reward.Mods) == "table"
			and CogAmulet.IsCog(reward.Type)
		then
			return reward
		end
	end
	return nil
end

const function get_weights(): { [string]: number? }
	const weights = {}
	for _, stat in CogAmulet.Stats do
		const value = Config.Values[stat.ID]
		weights[stat.ID] = if type(value) == "number" then value else nil
	end
	return weights
end

local last_offer: CogAmulet.Amulet?

const function on_offer(rewards: unknown, amulets: unknown)
	const new = find_cog(rewards)
	last_offer = new
	if not new or not Config.State.amulet_cog then
		return
	end

	const old = if type(amulets) == "table" then (amulets :: any).Cog else nil
	const accept = CogAmulet.Decide(new, old, {
		keep_old = Config.State.amulet_cog_old,
		weights = get_weights(),
	})

	const console = assert(State.Console)
	if accept == nil then
		console.Warn("Choose the cog amulet yourself, or set what you want in Configure Amulet (Cog)")
		return
	end

	--in case the player was faster, or another offer came
	task.wait(ANSWER_DELAY)
	const frame = ScreenGui.RewardsPopUp
	if last_offer ~= new or not State.Active or not Config.State.amulet_cog or not frame.Visible then
		return
	end
	last_offer = nil

	const event = Remotes.Event :: any
	if accept then
		const module = require(Amulets) :: any
		console.Log("Equipping the new", new.Type)
		event.ClientAcceptAmulet("Cog", new.Type, Remotes.SecureCall(module.ModsDescription, Amulets, new))
	else
		console.Log("Keeping the old cog amulet instead of the new", new.Type)
		event.ClientRejectAmulet("Cog", new.Type)
	end
	Remotes.SecureCall((require(PopUp) :: any).Close, PopUp)
end

Listeners.Add("cog_amulet", (Remotes.Events :: any).ServerOfferReward.OnClientEvent:Connect(on_offer))
return nil
