const Types = require("@s/types")
const State = require("@s/state")
const StateConfig = require("@s/core/config").State

const Remotes = require("@s/remotes")
const Quests = require("@s/features/quests")
const StickerFiles = require("@s/features/sticker_files")
const Sources = require("@s/features/sticker_sources")
const Core = require("@s/features/toys_core")

--- The server can refuse, don't send the same one again for a while
const RETRY_SECONDS = 600
const sent: { [string]: number? } = {}

const function sent_recently(id: string): boolean
	const last = sent[id]
	return last ~= nil and os.clock() - last < RETRY_SECONDS
end

--Both only do one at a time and nothing yields between the check and the remote, so the cache can't change in between

--- Returns true if it discarded one
const function Sticker(): boolean
	if not StateConfig.stacker_discard or next(StateConfig.discard_stickers) == nil then
		return false
	end

	for _, sticker in StickerFiles.Book(Remotes.Cache()) do
		if
			not sent_recently(sticker.ID)
			and Core.CanDiscardSticker(sticker, StickerFiles.Defs, StateConfig.discard_stickers)
			and not Quests.QuestStickers()[StickerFiles.Defs[sticker.TypeID].Name]
		then
			sent[sticker.ID] = os.clock()
			assert(State.Console).Log("Discarding sticker:", StickerFiles.Defs[sticker.TypeID].Name)
			Remotes.Event.StickerDiscard(sticker.File, false)
			return true
		end
	end
	return false
end

--- Makes space in a full book with an extra copy. Returns the name of what it discarded
const function Spare(): string?
	const sticker = Core.SpareSticker(
		StickerFiles.Book(Remotes.Cache()) :: any,
		StickerFiles.Defs,
		Quests.QuestStickers(true),
		Sources.EasyToReplace :: any
	)
	if not sticker or sent_recently(sticker.ID) then
		return nil
	end

	sent[sticker.ID] = os.clock()
	Remotes.Event.StickerDiscard((sticker :: any).File, false)
	return StickerFiles.Defs[sticker.TypeID].Name
end

--- Returns true if it deleted one. Never looks at the case, that's where equipped ones are
const function Beequip(): boolean
	if not StateConfig.bq_del or next(StateConfig.delete_beequips) == nil then
		return false
	end

	const beequips = Remotes.Cache().Beequips
	const in_case: { [string]: boolean? } = {}
	for _, entry in beequips.Case do
		const id = Core.BeequipID(entry.IDs)
		if id then
			in_case[id] = true
		end
	end

	for _, files: { Types.BeequipFile } in { beequips.Storage, beequips.Inbox } do
		for _, file in files do
			const id = Core.BeequipID(file.IDs)
			if
				id
				and not sent_recently(id)
				and Core.CanDeleteBeequip(
					file :: any,
					Remotes.BeequipTypes[file.T],
					StateConfig.delete_beequips,
					StateConfig.bq_del_max,
					in_case
				)
			then
				sent[id] = os.clock()
				assert(State.Console).Log(`Deleting beequip: {file.T} ({string.format("%.2f", file.Q * 5)}★)`)
				Remotes.Event.BeequipEvent("Discard", { BeequipIDs = file.IDs })
				return true
			end
		end
	end
	return false
end

return {
	Sticker = Sticker,
	Spare = Spare,
	Beequip = Beequip,
}
