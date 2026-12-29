--[[
	Fireflies and rune anomalies: what is wanted and where it can be done now.
	tasks/main/24.runes and tasks/main/26.fireflies do the work, both are always in the queue and look at this module.

	Kinds:
		"Fireflies"        any field, only at night
		"Sunflower Beams"  Sunflower Field, stats RuneAnomalies.SunflowerBeamsLevelUps / SunflowerBeamsReachedLevel
		"Bramble"          Rose Field, stats RuneAnomalies.BramblesDefeated / TenaciousBramblesDefeated /
		                   RosebudReachedLevel, item RedExtract
		"Bamboo Shoots"    Bamboo Field, stat RuneAnomalies.BambooShootsGrown, item BlueExtract
		RuneAnomalies.Activated counts for each of the three rune kinds, so want all of them for it.

	For quests (these work with the "fireflies" and "runes" switches off, and ignore the allowed kinds):
		Happenings.SetWanted(fireflies: boolean?, runes: { [kind]: boolean? }?)
			Replaces everything that was wanted before. Call it whenever the quests change, SetWanted() clears it.
			Happenings.Wanted.Tenacious = true (set it after SetWanted) goes for Tenacious Brambles first.
		Happenings.Wanted = { Fireflies: boolean?, Runes: { [kind]: boolean? }, Tenacious: boolean? }
			What SetWanted fills, it can be changed directly too.
		Quests.State.Tasks.Fireflies / .Runes (true, or a map with kinds or field names) are also read.

	Happenings.Available(kind): string?
		The field where it can be done right now: there are fireflies, the anomaly is running, or a rune is ready
		and an active Hive Combo has its shape. nil if there is nothing to do.
	Happenings.Blocker(kind): string?
		Why a rune kind can't be started, as text for the user. nil if it's available.
	Happenings.IsWanted(kind): boolean
		True if the settings or a quest want it.
]]

const Types = require("@s/types")
const StateConfig = require("@s/core/config").State
const Items = require("@s/listeners/state").Items

const State = require("@s/state")
const Player = require("@s/services").LocalPlayer

const Remotes = require("@s/remotes")
const SecureCall = Remotes.SecureCall
const Runes = Remotes.Runes :: any
const LocalRunes = Remotes.LocalRunes :: any

const FindField = require("@s/movement/field").Find
const FieldAvailable = require("@s/features/field_available")
const tasks = require("@s/features/quests").State.Tasks :: any

--too late to get anything done
const MIN_TIME_LEFT = 10

export type RuneEntry = {
	read ID: number,
	read Field: string,
	read CFrame: CFrame,
	read Shape: string,
	read Cooldown: number?,
	read LastUsed: number?,
	read SilentSince: number?,
	read Busy: boolean?,
	read Closed: boolean?,
	read Sunk: boolean?,
	--- Natural runes have no cooldown but go away at `Ends`
	read Natural: boolean?,
	read Ends: number?,
}

export type Rune = {
	read Entry: RuneEntry,
	read Model: Instance?,
	read Hold: any,
}

const Kinds: { Types.AnomalyKind } = { "Sunflower Beams", "Bramble", "Bamboo Shoots" }

const Fields: { [Types.AnomalyKind]: string } = {
	["Sunflower Beams"] = "Sunflower Field",
	Bramble = "Rose Field",
	["Bamboo Shoots"] = "Bamboo Field",
}

--children of workspace.Happenings while an anomaly runs, their events are called <name>Event
const KindByFolder: { [string]: Types.AnomalyKind } = {
	SunflowerBeamsAnomaly = "Sunflower Beams",
	BrambleAnomaly = "Bramble",
	BambooMinigame = "Bamboo Shoots",
}

const Wanted: { Fireflies: boolean?, Runes: { [string]: boolean? }, Tenacious: boolean? } = { Runes = {} }

--anomalies the player can't do, for example after dying too often
const Ignored: { [Instance]: boolean? } = setmetatable({}, { __mode = "k" }) :: any
--rune id -> os.clock when it can be tried again
const RetryAt: { [number]: number? } = {}

const function SetWanted(fireflies: boolean?, runes: { [string]: boolean? }?)
	Wanted.Fireflies = fireflies or nil
	Wanted.Tenacious = nil
	table.clear(Wanted.Runes)

	for kind, value in runes or {} do
		Wanted.Runes[kind] = value or nil
	end
end

const function IsWanted(kind: string): boolean
	if kind == "Fireflies" then
		return StateConfig.fireflies or Wanted.Fireflies == true or tasks.Fireflies ~= nil and tasks.Fireflies ~= false
	end

	const field = Fields[kind :: Types.AnomalyKind]
	if not field then
		return false
	end

	const runes = tasks.Runes
	return StateConfig.runes and not StateConfig.runes_bl[kind]
		or Wanted.Runes[kind] == true
		or runes == true
		or type(runes) == "table" and (runes[kind] == true or runes[field] == true)
end

--- The running anomaly, unless it's almost over or given up
const function Anomaly(kind: string): Types.AnomalyData?
	const data = Items.Anomaly[kind]
	if not data or not data.Folder.Parent or Ignored[data.Folder] or not FieldAvailable(data.Field) then
		return nil
	end

	const time_left = if data.End then data.End - workspace:GetServerTimeNow() else math.huge
	return if time_left > 0 then data else nil
end

--every player has their own runes, the game keeps them in this table
const function get_runes(): { [number]: Rune }
	const list = debug.getupvalue(LocalRunes.FindRune, 3)
	return if type(list) == "table" then list else {}
end

const function has_combo(rune: Rune): boolean
	const ok, combo = pcall(SecureCall, LocalRunes.FindCombo, Remotes.LocalRunesScript, Player, rune.Model)
	return ok and combo ~= nil
end

--- "ready", "change" (no combo fits but the shape can be changed) or why it can't be used
const function get_rune_state(rune: Rune): string
	const entry = rune.Entry
	const now = workspace:GetServerTimeNow()

	if not rune.Model or rune.Hold or entry.Busy or entry.Sunk then
		return "the Rune is busy"
	elseif entry.Ends and entry.Ends - now < MIN_TIME_LEFT then
		return "the Natural Rune is about to disappear"
	end

	const cooldown = Runes.GetCooldownLeft(entry.LastUsed, entry.Cooldown)
	if cooldown > 0 then
		return `the Rune is sleeping for {math.ceil(cooldown / 60)} more minutes`
	elseif has_combo(rune) then
		return if entry.Closed then "the Rune is closed" else "ready"
	elseif not entry.Natural and Runes.GetChangeLeft(entry.SilentSince) == 0 then
		return "change"
	end
	return "no active Hive Combo has the shape of the Rune"
end

--- A rune of this kind that can be used, true if it only needs its shape changed
const function FindRune(kind: string): (Rune?, boolean?)
	const field = Fields[kind :: Types.AnomalyKind]
	--the server refuses to start a second anomaly in the same field
	if not field or Items.Anomaly[kind] or not FieldAvailable(field) then
		return nil, nil
	end

	local change: Rune?
	for id, rune in get_runes() do
		if rune.Entry.Field == field and os.clock() >= (RetryAt[id] or 0) then
			const state = get_rune_state(rune)
			if state == "ready" then
				return rune, false
			elseif state == "change" and StateConfig.runes_change then
				change = rune
			end
		end
	end
	return change, change ~= nil
end

--- The nearest field with fireflies, the current one if there are some in it
const function FireflyField(): string?
	const pos = State.Root.Position
	local nearest: string?
	local nearestd = math.huge

	for firefly in Items.Firefly do
		if firefly.Parent then
			const field = FindField(firefly.Position)
			const distance = (firefly.Position - pos).Magnitude
			if field and distance < nearestd and FieldAvailable(field) then
				nearest, nearestd = field, distance
			end
		end
	end
	return nearest
end

const function FindKind(field: string): Types.AnomalyKind
	for kind, name in Fields do
		if name == field then
			return kind
		end
	end
	error(`No anomaly in {field}`)
end

const function Available(kind: string): string?
	if kind == "Fireflies" then
		return FireflyField()
	end

	const field = Fields[kind :: Types.AnomalyKind]
	if not field then
		return nil
	elseif Anomaly(kind) then
		return field
	end

	const rune, change = FindRune(kind)
	return if rune and not change then field else nil
end

const function Blocker(kind: string): string?
	if Available(kind) then
		return nil
	elseif kind == "Fireflies" then
		return "there are no fireflies, they come at night"
	end

	const field = Fields[kind :: Types.AnomalyKind]
	if not field then
		return `unknown kind {kind}`
	elseif not FieldAvailable(field) then
		return `{field} is not available`
	end

	local reason = `there is no Rune in {field}`
	for id, rune in get_runes() do
		if rune.Entry.Field == field then
			const state = get_rune_state(rune)
			reason = if state == "ready"
				then "the last try failed, waiting"
				elseif state == "change" then "no active Hive Combo has the shape of the Rune, its shape can be changed"
				else state
		end
	end
	return reason
end

return {
	Kinds = Kinds,
	Fields = Fields,
	KindByFolder = KindByFolder,

	Wanted = Wanted,
	SetWanted = SetWanted,
	IsWanted = IsWanted,
	Available = Available,
	Blocker = Blocker,

	--for the tasks
	Ignored = Ignored,
	RetryAt = RetryAt,
	Anomaly = Anomaly,
	FindRune = FindRune,
	FindKind = FindKind,
	FireflyField = FireflyField,
}
