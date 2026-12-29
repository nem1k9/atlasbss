const Types = require("@s/types")
const Remotes = require("@s/remotes")
const Core = require("@s/features/toys_core")

const StickerFile = require(require("@s/services").ReplicatedStorage.Stickers.StickerFile) :: any

export type Sticker = Core.StickerInfo & {
	--- The table from the game, remotes need this one
	File: { number },
}

const Defs: { [number]: Core.StickerDef } = {}
for _, def in Remotes.StickerTypes :: any do
	Defs[def.ID] = def
end

--- Stickers in the book, without the ones in the inbox
const function Book(data: Types.ClientStatCache): { Sticker }
	const stickers = {}
	for _, entry in data.Stickers.Book do
		--new entries don't have the methods until the game reads them
		const file: any = if getmetatable(entry :: any) then entry else StickerFile.FromData(entry)
		table.insert(stickers, {
			ID = file:GetIDString(),
			TypeID = file.TypeID,
			Placed = file:IsPlaced(),
			File = file,
		})
	end
	return stickers
end

return {
	Defs = Defs,
	Book = Book,
}
