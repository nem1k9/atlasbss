export type Unlock = {
	Name: string,
	Group: string,

	--- How it unlocks, all that are set have to be true
	Toy: string?,
	Bees: number?,
	--- Gear from src/utils/constants/progression.luau
	Item: string?,
	Npc: string?,

	--- Only while this setting is on, it stays pending until then
	Requires: string?,
	--- Switches to turn on
	On: { string }?,
	--- Things to select in a dropdown
	Select: { [string]: string }?,
}

const GROUPS = {
	"Beesmas Toys",
	"Toys",
	"Dispensers",
	"Memory Match",
	"Field Boosters",
	"Gear",
	"Planters",
	"Quests",
	"Bosses",
}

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
		Name = "Winter Memory Match",
		Toy = "Winter Memory Match",
		On = { "memorymatch_winter" },
	},
	{ Group = "Beesmas Toys", Name = "Snowbear", Toy = "Snowbear", On = { "snowbear" } },
	{ Group = "Beesmas Toys", Name = "Robo Party", Toy = "Robo Party Cake", On = { "roboparty", "roboparty_spawn" } },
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
	{ Group = "Toys", Name = "Honeystorm", Toy = "Honeystorm", On = { "honeystorm" } },
	{ Group = "Toys", Name = "Sprout Summoner", Toy = "Sprout Summoner", On = { "sprout_summoner" } },
	{ Group = "Toys", Name = "Mythic Meteor Shower", Toy = "Mythic Meteor Shower", On = { "meteor" } },

	{ Group = "Memory Match", Name = "Memory Match", Toy = "Memory Match", On = { "memorymatch_basic" } },
	{ Group = "Memory Match", Name = "Mega Memory Match", Toy = "Mega Memory Match", On = { "memorymatch_mega" } },
	{ Group = "Memory Match", Name = "Night Memory Match", Toy = "Night Memory Match", On = { "memorymatch_night" } },
	{
		Group = "Memory Match",
		Name = "Extreme Memory Match",
		Toy = "Extreme Memory Match",
		On = { "memorymatch_extreme" },
	},

	{ Group = "Gear", Name = "Red Cannon", Toy = "Red Cannon", On = { "cannon" } },
	{ Group = "Gear", Name = "Glider", Item = "Glider", On = { "glider" } },
	{ Group = "Gear", Name = "Honey Mask", Item = "Honey Mask", On = { "convert_honey_mask" } },

	--far above the bees that open their area, so that they can be killed
	{ Group = "Bosses", Name = "King Beetle", Bees = 25, On = { "king_beetle" } },
	{ Group = "Bosses", Name = "Tunnel Bear", Bees = 30, On = { "tunnel_bear" } },
	{ Group = "Bosses", Name = "Mondo Chick", Bees = 35, On = { "mondo" } },
	{ Group = "Bosses", Name = "Coconut Crab", Bees = 40, On = { "crab" } },
}

const DISPENSERS: { [string]: string } = {
	["Honey Dispenser"] = "dispenser_honey",
	["Blueberry Dispenser"] = "dispenser_blueberry",
	["Strawberry Dispenser"] = "dispenser_strawberry",
	["Treat Dispenser"] = "dispenser_treat",
	["Coconut Dispenser"] = "dispenser_coconut",
	["Free Ant Pass Dispenser"] = "dispenser_antpass",
	["Free Robo Pass Dispenser"] = "dispenser_robopass",
	["Free Royal Jelly Dispenser"] = "dispenser_royaljelly",
	["Glue Dispenser"] = "dispenser_glue",
}
for toy, id in DISPENSERS do
	table.insert(list, { Group = "Dispensers", Name = toy, Toy = toy, On = { id } })
end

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

return {
	Groups = GROUPS,
	List = list,
}
