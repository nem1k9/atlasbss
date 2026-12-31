export type Unlock = {
	Name: string,
	Group: string,

	--- How it unlocks, all that are set have to be true
	Toy: string?,
	--- Gear from src/utils/constants/progression.luau
	Item: string?,
	Npc: string?,
	--- At least `Count` bees of these types together
	Types: { string }?,
	Count: number?,
	--- A passive of the star amulet
	Passive: string?,
	--- Jump power, without buffs that is only possible with better boots
	Jump: number?,
	--- Only for this kind of route
	Color: string?,

	--- Only while this setting is on, it stays pending until then
	Requires: string?,
	--- Switches to turn on
	On: { string }?,
	--- Things to select in a dropdown
	Select: { [string]: string }?,
	--- Other values to set
	Set: { [string]: string }?,

	--- Turned on once even if the account had it before
	Always: boolean?,
	--- The version of the list that added it. Accounts that already have it only remember it
	Since: number?,
}

--- Has to go up when unlocks are added
const VERSION = 2

const GROUPS = {
	"Beesmas Toys",
	"Toys",
	"Field Boosters",
	"Gear",
	"Planters",
	"Quests",
	"Bee Abilities",
}

--Only what makes farming faster or is done in a few seconds. Mobs, bosses, memory matches, sprouts, events and
--dispensers take the player away from the field for longer, so these are only turned on by hand.
const list: { Unlock } = {
	{ Group = "Beesmas Toys", Name = "Beesmas Feast", Toy = "Beesmas Feast", On = { "beesmas_feast" } },
	{ Group = "Beesmas Toys", Name = "Stockings", Toy = "Stockings", On = { "stockings" } },
	{ Group = "Beesmas Toys", Name = "Samovar", Toy = "Samovar", On = { "samovar" } },
	{ Group = "Beesmas Toys", Name = "Onett's Lid Art", Toy = "Onett's Lid Art", On = { "onett_lid_art" } },
	{ Group = "Beesmas Toys", Name = "Honeyday Candles", Toy = "Honeyday Candles", On = { "candles" } },
	{ Group = "Beesmas Toys", Name = "Snow Machine", Toy = "Snow Machine", On = { "snow_machine" } },
	{ Group = "Beesmas Toys", Name = "Gingerbread House", Toy = "Gingerbread House", On = { "gingerbread_house" } },
	{
		Group = "Beesmas Toys",
		Name = "Gummy Beacon",
		Toy = "Gummy Beacon",
		On = { "gummy_beacon", "gummy_beacon_activate" },
	},
	{
		Group = "Beesmas Toys",
		Name = "Honey Wreath",
		Toy = "Honey Wreath",
		On = { "convert_instant" },
		Select = { convert_allowed_instants = "Honey Wreath" },
	},

	{ Group = "Toys", Name = "Wealth Clock", Toy = "Wealth Clock", On = { "wealth_clock" } },

	{ Group = "Gear", Name = "Red Cannon", Toy = "Red Cannon", On = { "cannon" }, Always = true },
	{ Group = "Gear", Name = "Glider", Item = "Glider", On = { "glider" }, Always = true },
	--with less only one or two of them can be used
	{ Group = "Gear", Name = "Jump Shortcuts", Jump = 75, On = { "jump_shortcuts" }, Always = true },
	{ Group = "Gear", Name = "Honey Mask", Item = "Honey Mask", On = { "convert_honey_mask" } },

	--what the honey mask is changed back to
	{
		Group = "Gear",
		Name = "Diamond Mask",
		Item = "Diamond Mask",
		Color = "Blue",
		Set = { convert_default_mask = "Diamond Mask" },
		Since = 2,
	},
	{
		Group = "Gear",
		Name = "Demon Mask",
		Item = "Demon Mask",
		Color = "Red",
		Set = { convert_default_mask = "Demon Mask" },
		Since = 2,
	},
	{
		Group = "Gear",
		Name = "Gummy Mask",
		Item = "Gummy Mask",
		Color = "White",
		Set = { convert_default_mask = "Gummy Mask" },
		Since = 2,
	},
	{ Group = "Gear", Name = "Petal Wand", Item = "Petal Wand", On = { "petals" }, Since = 2 },
	{
		Group = "Gear",
		Name = "Coconut Canister",
		Item = "Coconut Canister",
		On = { "coconuts", "showers" },
		Since = 2,
	},

	{ Group = "Bee Abilities", Name = "Duped Tokens", Types = { "Digital" }, On = { "duped_tokens" }, Since = 2 },
	{ Group = "Bee Abilities", Name = "Fuzz Bombs", Types = { "Fuzzy" }, On = { "fuzzbombs" }, Since = 2 },
	{ Group = "Bee Abilities", Name = "Clouds", Types = { "Windy" }, On = { "clouds" }, Since = 2 },
	{ Group = "Bee Abilities", Name = "Balloons", Types = { "Buoyant" }, On = { "balloons" }, Since = 2 },
	{ Group = "Bee Abilities", Name = "Precise Crosshairs", Types = { "Precise" }, On = { "precise" }, Since = 2 },
	--one of them is in most hives, walking to its bubbles or flames is only worth it with more
	{
		Group = "Bee Abilities",
		Name = "Bubbles",
		Types = { "Bubble", "Tadpole" },
		Count = 2,
		On = { "bubbles" },
		Since = 2,
	},
	{ Group = "Bee Abilities", Name = "Flames", Types = { "Fire", "Demon" }, Count = 2, On = { "flames" }, Since = 2 },
	{ Group = "Bee Abilities", Name = "Pop Star", Passive = "Pop Star", On = { "pop_star" }, Since = 2 },
	{
		Group = "Bee Abilities",
		Name = "Scorching Star",
		Passive = "Scorching Star",
		On = { "scorching" },
		Since = 2,
	},
	{ Group = "Bee Abilities", Name = "Gummy Star", Passive = "Gummy Star", On = { "gummy_star" }, Since = 2 },
}

for _, toy in { "Field Booster", "Blue Field Booster", "Red Field Booster" } do
	table.insert(list, {
		Group = "Field Boosters",
		Name = toy,
		Toy = toy,
		On = { "boosters_enabled" },
		Select = { boosters_allowed = toy },
	})
end

--- The bears that need more bees, every other one is available from the start
const NPCS = {
	"Panda Bear",
	"Science Bear",
	"Dapper Bear",
	"Polar Bear",
	"Honey Bee",
	"Riley Bee",
	"Bucko Bee",
	"Onett",
	"Spirit Bear",
}
for _, npc in NPCS do
	const key = string.lower((string.gsub(npc, " ", "")))
	table.insert(list, {
		Group = "Quests",
		Name = `{npc} Quests`,
		Npc = npc,
		Requires = "quest_enabled",
		On = { `quest_{key}` },
		Select = { quest_claim = npc },
	})
	table.insert(list, {
		Group = "Quests",
		Name = `{npc} Beesmas Quests`,
		Npc = npc,
		Requires = "quest_xmas",
		On = { `quest_xmas_{key}` },
		Select = { quest_xmas_claim = npc },
	})
end

--these have their own switch, everything else is only done while Auto Toys is on
const NOT_TOYS: { [string]: boolean? } = {
	["Red Cannon"] = true,
	["Honey Wreath"] = true,
}
for _, unlock in list do
	if unlock.Toy and unlock.On and not NOT_TOYS[unlock.Toy] then
		table.insert(unlock.On, "toys_enabled")
	end
end

return {
	Version = VERSION,
	Groups = GROUPS,
	List = list,
}
