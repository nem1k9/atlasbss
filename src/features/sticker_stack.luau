const Types = require("@s/types")
const State = require("@s/state")
const Context = State.Context
const StateConfig = require("@s/core/config").State

const Remotes = require("@s/remotes")
const StickerFiles = require("@s/features/sticker_files")
const Core = require("@s/features/toys_core")

const Services = require("@s/services")
const WaitWhile = Services.WaitWhile
const StackModule = Services.ReplicatedStorage.StickerStack
const Stack = require(StackModule) :: any
const Machine = require(StackModule.StickerStackMachine) :: any

const TICKET_COST = Stack.BOOST_TICKET_COST

--sent already, the cache can be a bit behind
const used: { [string]: boolean? } = {}

const function boost_left(): number
	const tile = Remotes.GetBuffTile("Sticker Stack")
	return if tile then math.max(tile.TimerStart + tile.TimerDur - workspace:GetServerTimeNow(), 0) else 0
end

const function find_sticker(data: Types.ClientStatCache): Types.OwnedSticker?
	const book = StickerFiles.Book(data)
	const stack = data.Stickers.Stack
	const found = Core.StackSticker(
		book :: any,
		StickerFiles.Defs,
		StateConfig.stacker_stickers,
		if stack and stack.IDs then stack.IDs else {},
		used
	)
	return found :: any
end

const function can_use_tickets(data: Types.ClientStatCache): boolean
	return StateConfig.stacker_tickets and (data.Eggs.Ticket or 0) >= TICKET_COST
end

const function GetCooldown(data: Types.ClientStatCache): number
	const left = boost_left()
	if left > 0 then
		return left
	end

	const off_cooldown = Remotes.SecureCall(Stack.IsOffCooldown, StackModule, data)
	return if off_cooldown and (find_sticker(data) or can_use_tickets(data)) then 0 else 30
end

--- Only call this when `GetCooldown` is 0
const function Activate(): boolean
	const console = assert(State.Console)

	--the game does this when the menu opens, without it the stack in the cache never updates
	Remotes.SecureCall(Machine.InitListeners, StackModule.StickerStackMachine)

	--nothing yields between this check and the remote
	const data = Remotes.Cache()
	const sticker = find_sticker(data)

	if sticker then
		const def = assert(StickerFiles.Defs[sticker.TypeID])
		console.Log("Adding", def.Name, "to the Sticker Stack")
		used[sticker.ID] = true
		Remotes.Event.StickerStackActivate(sticker.File)
	elseif can_use_tickets(data) then
		console.Log("Using", TICKET_COST, "tickets for the Sticker Stack")
		Remotes.Event.StickerStackActivate("Tickets")
	else
		return true
	end

	const activated = WaitWhile(function()
		return not Context.Cancelled and boost_left() <= 0
	end, 15)

	if not activated then
		console.Warn("The Sticker Stack did not activate")
	end
	return activated and not Context.Cancelled
end

return {
	GetCooldown = GetCooldown,
	Activate = Activate,
}
