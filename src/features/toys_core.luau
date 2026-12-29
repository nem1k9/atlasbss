--!strict
-- Decisions about spending and deleting things, with no Roblox access.

type Set = { [string]: boolean? }

export type StickerDef = {
	ID: number,
	Name: string,
	CosmeticType: string?,
	StackBuffDesc: string?,
	Limited: boolean?,
	Beesmas: boolean?,
	DescSources: { string }?,
	TradeLimit: number?,
	System: boolean?,
	Test: boolean?,
	RedeemReqs: any?,
}
export type StickerInfo = {
	ID: string,
	TypeID: number,
	Placed: boolean,
}
type BeequipFile = {
	T: string?,
	Q: number?,
	IDs: { number }?,

	--set once it was waxed
	W: { any }?,
	UC: number?,
	RC: number?,
	OS: number?,
}
type BeequipDef = {
	Permanent: boolean?,
	Unique: boolean?,
}
type Offer = {
	Packs: { { Category: string?, Type: string? } }?,
	Cost: { { Category: string?, Type: string?, Amount: number? } }?,
	CycleCount: number?,
	CycleLimit: number?,
	NextUpdate: number?,
	Version: number?,
}

const function plain_sticker(def: StickerDef?): StickerDef?
	return if def
			and (def.CosmeticType or "Sticker") == "Sticker"
			and not def.System
			and not def.Test
			and not def.RedeemReqs
		then def
		else nil
end

--- The first sticker that can be added to the stack: selected, not placed and its type is not in the stack yet
const function StackSticker(
	book: { StickerInfo },
	defs: { [number]: StickerDef },
	selected: Set,
	stack: { number },
	used: Set
): StickerInfo?
	for _, info in book do
		const def = plain_sticker(defs[info.TypeID])
		if
			def
			and selected[def.Name] == true
			and def.StackBuffDesc
			and not info.Placed
			and not used[info.ID]
			and not table.find(stack, info.TypeID)
		then
			return info
		end
	end
	return nil
end

--- Only normal stickers that were selected. Placed, limited and trade limited ones can't be replaced, so they stay
const function CanDiscardSticker(info: StickerInfo, defs: { [number]: StickerDef }, selected: Set): boolean
	const def = plain_sticker(defs[info.TypeID])
	return def ~= nil and selected[def.Name] == true and not info.Placed and not def.Limited and not def.TradeLimit
end

--- One extra copy of the sticker there is the most of, at least one copy always stays in the book.
--- `keep` are names that are never used, `can_replace` says if another one is easy to get
const function SpareSticker(
	book: { StickerInfo },
	defs: { [number]: StickerDef },
	keep: Set,
	can_replace: (StickerDef) -> boolean
): StickerInfo?
	const copies: { [number]: number } = {}
	for _, info in book do
		copies[info.TypeID] = (copies[info.TypeID] or 0) + 1
	end

	local best: StickerInfo?, best_copies = nil, 1
	for _, info in book do
		const def = plain_sticker(defs[info.TypeID])
		if
			def
			and copies[info.TypeID] > best_copies
			and not info.Placed
			and not keep[def.Name]
			and not def.Limited
			and not def.TradeLimit
			and not def.Beesmas
			and can_replace(def)
		then
			best, best_copies = info, copies[info.TypeID]
		end
	end
	return best
end

const function BeequipID(ids: { number }?): string?
	if not ids or #ids ~= 4 then
		return nil
	end
	return table.concat(ids, "-")
end

--- `in_case` has the ids of every beequip in the case, equipped ones too
const function CanDeleteBeequip(
	file: BeequipFile,
	def: BeequipDef?,
	selected: Set,
	max_stars: number,
	in_case: Set
): boolean
	const id = BeequipID(file.IDs)
	const name = file.T
	const quality = file.Q
	if not id or not name or not quality or not def then
		return false
	end

	const waxed = file.W ~= nil and #file.W > 0 or (file.UC or 0) > 0 or (file.RC or 0) > 0 or file.OS ~= nil

	return selected[name] == true
		and not waxed
		and not def.Permanent
		and not def.Unique
		and not in_case[id]
		and quality * 5 <= max_stars
end

--- The beequip a shop slot sells if it was selected and can be bought now
const function WantedOffer(
	offer: Offer?,
	selected: Set,
	now: number,
	owned: (category: string, name: string?) -> number?
): string?
	const packs = if offer then offer.Packs else nil
	const cost = if offer then offer.Cost else nil
	if not offer or not packs or #packs ~= 1 or not cost or #cost == 0 then
		return nil
	end

	const pack = packs[1]
	const name = pack.Type
	if pack.Category ~= "Beequip" or not name or selected[name] ~= true then
		return nil
	end

	--without the limits it's unknown if it was bought already
	const count, limit, ends = offer.CycleCount, offer.CycleLimit, offer.NextUpdate
	if not count or not limit or count >= limit or not ends or ends <= now then
		return nil
	end

	for _, item in cost do
		const amount = item.Amount
		const has = if item.Category then owned(item.Category, item.Type) else nil
		if not amount or not has or has < amount then
			return nil
		end
	end
	return name
end

--- The selected nectar with the most time left that can be turned into a vial
const function CondenseNectar(
	selected: Set,
	time_left: (nectar: string) -> number,
	vials: (nectar: string) -> number,
	cost: number,
	max_vials: number
): string?
	local best: string?
	local best_time = cost

	for nectar, enabled in selected do
		if enabled and vials(nectar) < max_vials then
			const left = time_left(nectar)
			if left > best_time or left == best_time and best == nil then
				best = nectar
				best_time = left
			end
		end
	end
	return best
end

type BoostOptions = {
	Wanted: number,
	--- Another booster has to start the boost
	Required: boolean,
	--- A dice only adds to a boost with at least this many seconds left
	DiceTime: number,
	--- Glitter can be used and the player is in the field to boost
	Glitter: boolean,
	--- Allowed and owned dice, best first
	Dice: { string },
}

--- Which item to use to boost the field, or nil. `stacks` is 0 without a boost
const function BoostItem(stacks: number, left: number, options: BoostOptions): string?
	if stacks >= options.Wanted or options.Required and stacks == 0 then
		return nil
	end

	--the only one that always boosts the right field
	if options.Glitter then
		return "Glitter"
	end

	if stacks > 0 and left < options.DiceTime then
		return nil
	end
	return options.Dice[1]
end

return {
	StackSticker = StackSticker,
	CanDiscardSticker = CanDiscardSticker,
	SpareSticker = SpareSticker,
	BeequipID = BeequipID,
	CanDeleteBeequip = CanDeleteBeequip,
	WantedOffer = WantedOffer,
	CondenseNectar = CondenseNectar,
	BoostItem = BoostItem,
}
