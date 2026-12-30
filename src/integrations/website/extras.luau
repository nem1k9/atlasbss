--The parts of the website that need more than the usual stats: amulets, the blender, Dapper Bear's shop,
--stickers, beequips and the pictures of all of them

const Types = require("@s/types")
const Core = require("@s/integrations/website/core")
const Remotes = require("@s/remotes")
const HiveCells = require("@s/features/quest_actions/core").Cells
const Nectars = require("@s/utils/constants/planters/nectars")

const Services = require("@s/services")
const ReplicatedStorage = Services.ReplicatedStorage

const Amulets = require(ReplicatedStorage.Amulets) :: any
const Buffs = require(ReplicatedStorage.Buffs) :: any
const EggTypes = require(ReplicatedStorage.EggTypes) :: any
const NectarTypes = require(ReplicatedStorage.NectarTypes) :: any
const StickerFile = require(ReplicatedStorage.Stickers.StickerFile) :: any
const ShopOffers = (require(ReplicatedStorage.ShopTools.CyclingShopTools) :: any).Cache
const Recipes = debug.getupvalue(require(ReplicatedStorage.BlenderRecipes).Get, 1) :: {
	[string]: { Time: number }?,
}

const DAPPER_SLOTS = 6

const Number = Core.Number
const icons: { [string]: { [string]: string } } = { items = {}, buffs = {}, amulets = {}, stickers = {}, beequips = {} }

const function add_icon(kind: string, name: string, icon: unknown)
	const id = Core.IconID(icon)
	if id then
		icons[kind][name] = id
	end
end

const function get_egg(key: string): (string, unknown)
	const ok, data = pcall(EggTypes.Get, key)
	if ok and type(data) == "table" then
		return if type(data.DisplayName) == "string" then data.DisplayName else key, data.Icon
	end
	return key, nil
end

const function GetAmulets(data: any): { any }
	const result = {}
	for _, amulet in data.Amulets or {} do
		if type(amulet) ~= "table" or type(amulet.Type) ~= "string" then
			continue
		end

		const ok, text = pcall(Remotes.SecureCall, Amulets.ModsDescription, ReplicatedStorage.Amulets, amulet)
		const lines = {}
		for line in string.gmatch(if ok then tostring(text) else "", "[^\n]+") do
			table.insert(lines, Core.Text(line))
		end

		const def = Amulets.GetTypeDef(amulet.Type)
		add_icon("amulets", amulet.Type, if def then def.Icon else nil)
		table.insert(result, { n = amulet.Type, d = lines })
	end
	table.sort(result, function(a, b)
		return a.n < b.n
	end)
	return result
end

--- The blender runs on playtime, so the time left only counts while the game is open
const function GetBlender(data: any): any?
	const order = data.BlenderState
	const recipe = if type(order) == "table" then Recipes[order.Recipe] else nil
	if not recipe or not data.PlaytimeAtLoad or not data.LoadTime then
		return nil
	end

	const now = workspace:GetServerTimeNow()
	const playtime = data.PlaytimeAtLoad + (data.OfflineProgressTime or 0) + (now - data.LoadTime)
	const worked = math.max(playtime - order.StartTime, 0)
	const name, icon = get_egg(order.Recipe)
	add_icon("items", name, icon)

	return {
		n = name,
		c = math.min(math.floor(worked / recipe.Time), order.Count),
		a = order.Count,
		--rounded, or it would be sent again every time
		e = math.round((now + math.max(order.Count * recipe.Time - worked, 0)) / 10) * 10,
	}
end

const function GetDapper(data: any): { any }
	const now = workspace:GetServerTimeNow()
	const result = {}
	for slot = 1, DAPPER_SLOTS do
		const offer = ShopOffers[`Dapper Bundle {slot}`]
		const pack = if offer and offer.Packs then offer.Packs[1] else nil
		if not pack or type(pack.Type) ~= "string" or (Number(offer.NextUpdate) or 0) <= now then
			continue
		end

		local quality = pack.Quality or pack.Q or pack.Potential
		quality = if type(quality) == "table" then quality[1] else quality
		const count, limit = Number(offer.CycleCount), Number(offer.CycleLimit)
		const def = Remotes.BeequipTypes[pack.Type]
		add_icon("beequips", pack.Type, offer.Icon or if def then (def :: any).Icon else nil)

		const costs = {}
		for _, cost in offer.Cost or {} do
			const amount = Number(cost.Amount)
			if amount then
				table.insert(costs, { n = if cost.Type then get_egg(cost.Type) else "Honey", a = amount })
			end
		end
		table.insert(result, {
			n = pack.Type,
			q = if Number(quality) then math.floor(quality * 50) / 10 else nil,
			e = math.round(offer.NextUpdate),
			sold = if count and limit and count >= limit then true else nil,
			locked = if offer.Requirements and not Remotes.StatTools.CheckReqs(data, offer.Requirements)
				then true
				else nil,
			cost = costs,
		})
	end
	return result
end

const function count_stickers(list: { any }): { [string]: number }
	const counts = {}
	for _, entry in list do
		--the copy keeps the table of the game unchanged
		const name = StickerFile.FromData(table.clone(entry)):GetTypeName()
		if type(name) == "string" then
			counts[name] = (counts[name] or 0) + 1
			const def = (Remotes.StickerTypes :: any)[name]
			add_icon("stickers", name, if def then def.Image or def.Icon else nil)
		end
	end
	return counts
end

const function GetStickers(data: any): any
	return {
		size = Number(data.Stickers.BookSize),
		book = count_stickers(data.Stickers.Book),
		inbox = count_stickers(data.Stickers.Inbox),
	}
end

--- The names of every sticker by its kind. They never change
local index: { [string]: { string } }?
const function GetIndex(): { [string]: { string } }
	if index then
		return index
	end

	const result: { [string]: { string } } = {}
	for name, def in Remotes.StickerTypes :: any do
		if type(name) ~= "string" or def.Test or def.System then
			continue
		end
		const kind = def.CosmeticType or "Sticker"
		result[kind] = result[kind] or {}
		table.insert(result[kind], name)
		add_icon("stickers", name, def.Image or def.Icon)
	end
	for _, names in result do
		table.sort(names)
	end
	index = result
	return result
end

const function GetBeequips(data: any): any
	return Core.Beequips(data.Beequips, HiveCells(data.Honeycomb) :: any, function(name)
		const def = Remotes.BeequipTypes[name] :: any
		if not def then
			return nil
		end
		add_icon("beequips", name, def.Icon)
		return if def.Requirements then Number(def.Requirements.Lvl) else nil
	end)
end

--- Combos of the active buffs, nectars and permanent ones aren't interesting for a graph
const function ActiveBuffs(): { [string]: number }
	const now = workspace:GetServerTimeNow()
	const active = {}
	for name, tile in Remotes.GetBuffTiles() do
		const start, duration = Number(tile.TimerStart), Number(tile.TimerDur)
		if
			type(name) == "string"
			and start
			and duration
			--long ones are always on
			and duration <= 900
			and start + duration > now
			and not string.find(name, " Nectar$")
		then
			active[name] = Number(tile.Combo) or 1
		end
	end
	return active
end

--- The website has pictures from an older version of the game, the calculators and lists need the new ones too
local has_all = false
const function add_all()
	has_all = true
	for name, def in Remotes.BeequipTypes :: any do
		if type(name) == "string" and type(def) == "table" then
			add_icon("beequips", name, def.Icon)
		end
	end
	for _, recipe in Recipes :: any do
		for _, part in if type(recipe) == "table" then recipe.Ingredients or {} else {} do
			if type(part) == "table" and type(part.Type) == "string" then
				const name, icon = get_egg(part.Type)
				add_icon("items", name, icon)
			end
		end
	end
end

--- Call it after the others, they add the ones that they use
const function GetIcons(data: any): any
	if not has_all then
		add_all()
	end
	for key, amount in data.Eggs :: Types.CacheNumberMap do
		if type(amount) == "number" then
			const name, icon = get_egg(key)
			add_icon("items", name, icon)
		end
	end
	for name, planter in Remotes.PlanterTypes :: any do
		const _, icon = get_egg((string.gsub(name, "[%s%-]", "")) .. "Planter")
		add_icon("items", planter.DisplayName or name, icon)
	end
	const nectar_types = NectarTypes.GetTypes()
	for _, nectar in Nectars do
		const def = nectar_types[nectar]
		add_icon("buffs", `{nectar} Nectar`, if def then def.Icon else nil)
	end
	for name in Remotes.GetBuffTiles() do
		if type(name) == "string" and not icons.buffs[name] then
			const ok, def = pcall(Buffs.Get, name)
			add_icon("buffs", name, if ok and def then def.Icon else nil)
		end
	end
	return icons
end

return {
	GetAmulets = GetAmulets,
	GetBlender = GetBlender,
	GetDapper = GetDapper,
	GetStickers = GetStickers,
	GetIndex = GetIndex,
	GetBeequips = GetBeequips,
	GetIcons = GetIcons,
	ActiveBuffs = ActiveBuffs,
}
