const State = require("@s/state")
const StateConfig = require("@s/core/config").State

const Remotes = require("@s/remotes")
const Field = require("@s/movement/field")
const Core = require("@s/features/toys_core")

const DICE = { "Loaded Dice", "Smooth Dice", "Field Dice" }
const GLITTER_COOLDOWN = 905
--boosts show up a moment after using something
const USE_SECONDS = 4
const FAILED_SECONDS = 60

local next_use = 0
local pending: { Name: string, Amount: number }?

const function amount_of(name: string): number
	return Remotes.Cache().Eggs[(string.gsub(name, " ", ""))] or 0
end

--- The field that has to be boosted and its boost. Any allowed field counts when boosted fields are farmed
const function get_boost(): (string?, number, number)
	const blocked = StateConfig.boosters_fields_bl
	const now = workspace:GetServerTimeNow()

	const home = StateConfig.field
	local best: string? = if blocked[home] then nil else home
	local best_stacks, best_left = 0, 0

	for field in Field.FieldNames do
		if blocked[field] or field ~= home and not StateConfig.boosters_farm then
			continue
		end

		const tile = Remotes.GetBuffTile(`{field} Boost`)
		const left = if tile then tile.TimerStart + tile.TimerDur - now else 0
		const stacks = if tile and left > 0 then tile.Combo or 1 else 0

		if stacks > best_stacks then
			best, best_stacks, best_left = field, stacks, left
		end
	end

	return best, best_stacks, best_left
end

--- Uses at most one item. Never waits
return function()
	if os.clock() < next_use or not StateConfig.boosters_enabled then
		return
	end

	const last = pending
	if last then
		pending = nil
		if amount_of(last.Name) >= last.Amount then
			--the server didn't take it
			next_use = os.clock() + FAILED_SECONDS
			return
		end
	end

	const allowed = StateConfig.boosters_allowed
	const field, stacks, left = get_boost()
	if not field then
		return
	end

	const dice = {}
	for _, name in DICE do
		if allowed[name] and amount_of(name) > 0 then
			table.insert(dice, name)
		end
	end

	const last_glitter = Remotes.Cache().PlayerActiveTimes.Glitter
	const item = Core.BoostItem(stacks, left, {
		Wanted = StateConfig.boosters_wanted,
		Required = StateConfig.boosters_required,
		DiceTime = StateConfig.boosters_dice_time,
		Dice = dice,
		Glitter = allowed.Glitter == true
			and amount_of("Glitter") > 0
			and (not last_glitter or workspace:GetServerTimeNow() - last_glitter > GLITTER_COOLDOWN)
			and Field.Find(State.Root.Position) == field,
	})

	if not item then
		next_use = os.clock() + 1
		return
	end

	assert(State.Console).Log(`Using {item} ({field} boost x{stacks})`)
	pending = { Name = item, Amount = amount_of(item) }
	next_use = os.clock() + USE_SECONDS
	Remotes.Event.PlayerActivesCommand({ Name = item :: any })
end
