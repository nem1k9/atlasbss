const Manager = require("@s/core/manager")
const QuestNote = require("@s/features/quest_note")
const Config = require("@s/core/config")
const StateConfig = Config.State

const State = require("@s/state")
const Context = State.Context

const Services = require("@s/services")
const WaitWhile = Services.WaitWhile
const ReplicatedStorage = Services.ReplicatedStorage

const Remotes = require("@s/remotes")
const SecureCall = require("@s/remotes/secure_call")
const StickerTools = Remotes.StickerTools
const StickerFile = require(ReplicatedStorage.Stickers.StickerFile) :: any

const Quests = require("@s/features/quests")
const Wanted = Quests.State.Wanted
const Sources = require("@s/features/sticker_sources")
const Discard = require("@s/features/discard")

const Move = require("@s/movement").Move
const GetPath = require("@s/movement/pathfinding").GetPath

const CHECK_INTERVAL = 1
--the game allows clicks from 50 studs
const CLICK_RANGE = 45
const RETRY_SECONDS = 300
const SPOT_OFFSETS = { 5, 12, 25, -5, -12, -25 }
--the game starts to delete old stickers when the inbox has 200
const INBOX_LIMIT = 190

type StickerDef = Sources.Sticker & { ID: number, Image: string, CosmeticType: string? }
--- `Def` is nil for the ones of the Sticker-Seeker, what they are is only known after picking them up
type WallSticker = { ID: number, Part: BasePart, Def: StickerDef?, Image: string }

const Defs: { [number]: StickerDef } = {}
--the type in the list of the game is wrong when a sticker gets replaced, the image isn't
const WallImages: { [string]: StickerDef } = {}
for _, def in Remotes.StickerTypes :: any do
	Defs[def.ID] = def
	if Sources.OnWalls(def) then
		WallImages[def.Image] = def
	end
end

const params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
--flowers
params.RespectCanCollide = true

local next_check = 0
local warned_full = false
local next_free = 0
local warned_seeker = false
const retry_at: { [Instance]: number? } = setmetatable({}, { __mode = "k" }) :: any

const function to_file(entry: any): any
	--new entries don't have the methods until the game reads them
	return if getmetatable(entry) then entry else StickerFile.FromData(entry)
end

--- Everything in the book and inbox by its unique id
const function get_owned(): { [string]: any }
	const stickers = Remotes.Cache().Stickers
	const owned: { [string]: any } = {}

	for _, list in { stickers.Book, stickers.Inbox } do
		for _, entry in list do
			const file = to_file(entry)
			owned[file:GetIDString()] = file
		end
	end
	return owned
end

const function has_space(): boolean
	const stickers = Remotes.Cache().Stickers
	return #stickers.Book < stickers.BookSize or #stickers.Inbox < INBOX_LIMIT
end

const function empty_slot(): any
	return SecureCall(StickerTools.PlayerStatsToFirstEmptyBookIndex, ReplicatedStorage.Stickers, Remotes.Cache())
end

--- Discards one extra copy if the book is full. Returns the slot that is empty after it
const function free_slot(needed: string): any
	if not StateConfig.quest_stickers_free or os.clock() < next_free then
		return nil
	end

	--without an answer from the server it would discard more than one
	next_free = os.clock() + RETRY_SECONDS
	const console = assert(State.Console)
	const name = Discard.Spare()
	if not name then
		console.Warn(`No extra sticker can be discarded to make space for "{needed}"`)
		return nil
	end

	console.Log(`Discarding an extra "{name}" to make space for "{needed}"`)
	local slot: any
	WaitWhile(function()
		slot = empty_slot()
		return not slot
	end, 5)

	if slot then
		next_free = 0
	end
	return slot
end

--- Quests only count stickers in the book
const function claim_from_inbox(): boolean
	const data = Remotes.Cache()
	const console = assert(State.Console)

	for _, entry in data.Stickers.Inbox do
		const file = to_file(entry)
		const def = Defs[file.TypeID]
		if not def or not Wanted.Stickers[def.Name] then
			continue
		end

		const slot = empty_slot() or free_slot(def.Name)
		if not slot then
			if not warned_full then
				warned_full = true
				console.Warn(`Your Sticker Book is full, a quest needs "{def.Name}" from the inbox`)
			end
			return false
		end
		warned_full = false

		--same as the claim button
		if SecureCall(StickerTools.MoveStickerFromInboxToBook, ReplicatedStorage.Stickers, data, file, slot) then
			console.Log(`Moved "{def.Name}" from the inbox to the Sticker Book for a quest`)
			Remotes.Event.StickerClaimFromInbox(file)
			Quests.Reset()
			return true
		end
	end
	return false
end

const function seeker_equipped(): boolean
	return (Remotes.Cache() :: any).EquippedCollector == "Sticker-Seeker"
end

--- Tells the player once when the tool is missing, it can only be equipped in the Hive Hub
const function wants_seeker(): boolean
	if not Wanted.SeekerStickers then
		return false
	elseif seeker_equipped() then
		warned_seeker = false
		return true
	elseif not warned_seeker then
		warned_seeker = true
		assert(State.Console).Warn("Equip the Sticker-Seeker in the Hive Hub to do its quest")
	end
	return false
end

const function find_sticker(seeker: boolean): WallSticker?
	const start_pos = State.Root.Position
	const now = os.clock()
	local best: WallSticker?
	local best_distance = math.huge

	for _, sticker in Remotes.WallStickers do
		const part = sticker.Part
		const decal = if part and part.Parent then part:FindFirstChildOfClass("Decal") else nil
		if not decal or now < (retry_at[part] or 0) then
			continue
		end

		const is_seeker = sticker.Type == "Seeker"
		const def = if is_seeker then nil else WallImages[decal.Texture]
		if is_seeker and not seeker or not is_seeker and not def then
			continue
		end

		const wanted = is_seeker or Wanted.AnyWallSticker or def ~= nil and Wanted.Stickers[def.Name] ~= nil
		if not wanted and not (Wanted.WallStickers and StateConfig.quest_stickers_clear) then
			continue
		end

		--needed ones first, someone else could take it
		const distance = (part.Position - start_pos).Magnitude + (if wanted then 0 else 100000)
		if distance < best_distance then
			best = { ID = sticker.ID, Part = part, Def = def, Image = decal.Texture }
			best_distance = distance
		end
	end

	return best
end

--- Ground near the sticker that can be walked to, in front of it if possible
const function find_spot(part: BasePart): Vector3?
	params.FilterDescendantsInstances = { workspace.HiddenStickers, State.Character }

	for _, offset in SPOT_OFFSETS do
		const start = part.Position + part.CFrame.LookVector * offset
		const hit = workspace:Raycast(start, Vector3.new(0, -80, 0), params)
		const spot = if hit then hit.Position + Vector3.new(0, 3, 0) else nil

		if
			spot
			and (spot - part.Position).Magnitude < CLICK_RANGE
			and GetPath(State.Root.Position, spot, StateConfig.cannon, StateConfig.jump_shortcuts)
		then
			return spot
		end
	end
	return nil
end

--- Only discards the sticker that was just picked up, never one that was already there
const function discard_new(before: { [string]: any }, def: StickerDef)
	const console = assert(State.Console)
	local new_file: any

	WaitWhile(function()
		for id, file in get_owned() do
			if not before[id] and file.TypeID == def.ID then
				new_file = file
				return false
			end
		end
		return true
	end, 5)

	if not new_file then
		console.Warn(`Could not find the new "{def.Name}" sticker, it was not discarded`)
	elseif def.CosmeticType ~= "Sticker" or Quests.QuestStickers()[def.Name] then
		return
	elseif not StateConfig.quest_stickers_discard_rare and Sources.RareOnWalls(def) then
		console.Log(`Kept "{def.Name}" because it's rare`)
	else
		console.Log(`Discarded "{def.Name}", no quest needs it`)
		Remotes.Event.StickerDiscard(new_file, false)
	end
end

const function collect(sticker: WallSticker)
	const console = assert(State.Console)
	const part, def, image = sticker.Part, sticker.Def, sticker.Image
	const name = if def then def.Name else "Sticker-Seeker"
	const wanted = def == nil or Wanted.AnyWallSticker or Wanted.Stickers[name] ~= nil

	--also when it works, so a broken sticker can't block everything
	retry_at[part] = os.clock() + RETRY_SECONDS

	if (State.Root.Position - part.Position).Magnitude > CLICK_RANGE then
		--moving without a path resets the character
		const spot = find_spot(part)
		if not spot then
			console.Warn(`No path to the "{name}" sticker`)
			return
		end

		if wanted then
			QuestNote.Find({ "Wall Sticker", "Any Wall Sticker", "Seeker Sticker" }, { name })
		end
		console.Status(nil, if wanted then "Collecting quest sticker" else "Clearing sticker", name)
		if not Move(spot, `{name} sticker`) or Context.Cancelled then
			if Context.Cancelled then
				retry_at[part] = nil
			end
			return
		end
	end

	if not part.Parent then
		return
	elseif (State.Root.Position - part.Position).Magnitude > CLICK_RANGE then
		console.Warn(`Could not get close enough to the "{name}" sticker`)
		return
	end

	--someone could have taken it while walking and a new one is there now
	const decal = part:FindFirstChildOfClass("Decal")
	if not decal or decal.Texture ~= image then
		retry_at[part] = nil
		return
	end

	const before = get_owned()
	Remotes.Event.HiddenStickerEvent(sticker.ID)

	WaitWhile(function()
		return part.Parent ~= nil and decal.Texture == image
	end, 4)

	if part.Parent and decal.Texture == image then
		console.Warn(`Failed to collect the "{name}" sticker`)
		return
	end

	retry_at[part] = nil
	if wanted or not def then
		console.Log(`Collected "{name}" for a quest`)
		Quests.Reset()
	else
		discard_new(before, def)
	end
end

Manager.Add("wall_stickers", function()
	if not StateConfig.quest_enabled or not StateConfig.quest_stickers then
		Manager.EnabledTasks.wall_stickers = nil
		return true
	end

	if os.clock() < next_check then
		return true
	end

	Quests.Refresh()
	const seeker = wants_seeker()
	if next(Wanted.Stickers) == nil and not Wanted.AnyWallSticker and not seeker then
		next_check = os.clock() + CHECK_INTERVAL
		return true
	end

	if claim_from_inbox() then
		return false
	end

	const sticker = if has_space() then find_sticker(seeker) else nil
	if sticker then
		collect(sticker)
		return false
	end

	next_check = os.clock() + CHECK_INTERVAL
	return true
end, nil, { "Passive" })

const function refresh()
	next_check = 0
	const enabled = StateConfig.quest_enabled and StateConfig.quest_stickers
	Manager.Cancel("wall_stickers", enabled, State.Task1, "Cancelled", true)
end

refresh()
Config.Subscribe("quest_enabled", refresh)
Config.Subscribe("quest_stickers", refresh)

return nil
