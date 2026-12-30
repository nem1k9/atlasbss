export type Item = {
	Category: "Accessory" | "Collector" | "Sprinkler" | "Parachute" | "Eggs",
	--- Name in the data of the game if it is different
	Type: string?,
	Slot: string,
	--- Name in src/movement/shops.luau
	Shop: string,
	--- Honey, only to know which one of a slot is better
	Cost: number,
}

const Items: { [string]: Item } = {}

const function add(category: string, slot: string, shop: string, items: { [string]: number })
	for name, cost in items do
		Items[name] = { Category = category :: any, Slot = slot, Shop = shop, Cost = cost }
	end
end

add("Accessory", "Container", "BasicShop", { Pouch = 0, Jar = 650, Backpack = 5500, Canister = 22000 })
add("Accessory", "Container", "ProShop", {
	["Mega-Jug"] = 50000,
	Compressor = 160000,
	["Elite Barrel"] = 650000,
	["Port-O-Hive"] = 1250000,
})
add("Accessory", "Container", "RedHQ", { ["Red Port-O-Hive"] = 12500000 })
add("Accessory", "Container", "BlueHQ", { ["Blue Port-O-Hive"] = 12500000 })
add("Accessory", "Container", "Mountaintop", { ["Porcelain Port-O-Hive"] = 250000000 })
add("Accessory", "Container", "CoconutShop", { ["Coconut Canister"] = 25000000000 })

add("Accessory", "Hat", "BasicShop", { Helmet = 30000 })
add("Accessory", "Hat", "ProShop", { ["Propeller Hat"] = 2500000 })
add("Accessory", "Hat", "Mountaintop", { ["Beekeeper's Mask"] = 20000000 })
add("Accessory", "Hat", "BlueHQ", { ["Bubble Mask"] = 100000000 })
add("Accessory", "Hat", "RedHQ", { ["Fire Mask"] = 100000000 })
add("Accessory", "Hat", "MasterRoomShop", { ["Honey Mask"] = 100000000 })
add("Accessory", "Hat", "DiamondMaskShop", { ["Diamond Mask"] = 5000000000 })
add("Accessory", "Hat", "LavaShop", { ["Demon Mask"] = 5000000000 })
add("Accessory", "Hat", "GummyBearShop", { ["Gummy Mask"] = 5000000000 })

add("Accessory", "Boots", "BasicShop", { ["Basic Boots"] = 4400 })
add("Accessory", "Boots", "ProShop", { ["Hiking Boots"] = 2200000 })
add("Accessory", "Boots", "Mountaintop", { ["Beekeeper's Boots"] = 15000000 })
add("Accessory", "Boots", "CoconutShop", { ["Coconut Clogs"] = 10000000000 })
add("Accessory", "Boots", "GummyBearShop", { ["Gummy Boots"] = 100000000000 })

add("Accessory", "Belt", "BasicShop", { ["Belt Pocket"] = 14000 })
add("Accessory", "Belt", "ProShop", { ["Belt Bag"] = 440000 })
add("Accessory", "Belt", "Mountaintop", { ["Mondo Belt Bag"] = 12400000 })
add("Accessory", "Belt", "MasterRoomShop", { ["Honeycomb Belt"] = 75000000 })
add("Accessory", "Belt", "Petal Shop", { ["Petal Belt"] = 15000000000 })
add("Accessory", "Belt", "CoconutShop", { ["Coconut Belt"] = 7500000000000 })

add("Accessory", "Right Shoulder", "ProShop", { ["Brave Guard"] = 300000, ["Hasty Guard"] = 300000 })
add("Accessory", "Right Shoulder", "BlueHQ", {
	["Blue Guard"] = 1000000,
	["Elite Blue Guard"] = 5000000,
	["Bucko Guard"] = 30000000,
})
add("Accessory", "Right Shoulder", "MasterRoomShop", { ["Cobalt Guard"] = 200000000 })
add("Accessory", "Left Shoulder", "ProShop", { ["Bomber Guard"] = 300000, ["Looker Guard"] = 300000 })
add("Accessory", "Left Shoulder", "RedHQ", {
	["Red Guard"] = 750000,
	["Elite Red Guard"] = 5000000,
	["Riley Guard"] = 30000000,
})
add("Accessory", "Left Shoulder", "MasterRoomShop", { ["Crimson Guard"] = 200000000 })

add("Collector", "Collector", "BasicShop", {
	Scooper = 0,
	Rake = 800,
	Clippers = 2200,
	Magnet = 5500,
	Vacuum = 14000,
})
add("Collector", "Collector", "ProShop", {
	["Super-Scooper"] = 40000,
	Pulsar = 125000,
	["Electro-Magnet"] = 300000,
	Scissors = 850000,
	["Honey Dipper"] = 1500000,
})
add("Collector", "Collector", "BlueHQ", { ["Bubble Wand"] = 3500000, ["Tide Popper"] = 2500000000000 })
add("Collector", "Collector", "RedHQ", { Scythe = 3500000, ["Dark Scythe"] = 2500000000000 })
add("Collector", "Collector", "Mountaintop", {
	["Golden Rake"] = 20000000,
	["Spark Staff"] = 60000000,
	["Porcelain Dipper"] = 150000000,
})
add("Collector", "Collector", "Petal Shop", { ["Petal Wand"] = 1500000000 })
add("Collector", "Collector", "GummyBearShop", { Gummyballer = 10000000000000 })

add("Sprinkler", "Sprinkler", "BadgeBearersGuild", {
	["Basic Sprinkler"] = 1111111,
	["Silver Soakers"] = 22222222,
	["Golden Gushers"] = 333333333,
	["Diamond Drenchers"] = 4444444444,
	["The Supreme Saturator"] = 55555555555,
})
add("Parachute", "Parachute", "ProShop", { Parachute = 500000 })
add("Parachute", "Parachute", "Mountaintop", { Glider = 5000000 })

--- Only the ones that can be used forever. Blue and Red are the better one of two that cost the same
export type RoutePlanter = { Type: string, Cost: number, Color: string? }
const Planters: { [string]: RoutePlanter } = {
	["Plastic Planter"] = { Type = "Plastic", Cost = 750000 },
	["Candy Planter"] = { Type = "Candy", Cost = 5000000 },
	["Red Clay Planter"] = { Type = "Red Clay", Cost = 10000000, Color = "Red" },
	["Blue Clay Planter"] = { Type = "Blue Clay", Cost = 10000000, Color = "Blue" },
	["Tacky Planter"] = { Type = "Tacky", Cost = 50000000 },
	["Pesticide Planter"] = { Type = "Pesticide", Cost = 750000000 },
	["Heat-Treated Planter"] = { Type = "Heat-Treated", Cost = 750000000000, Color = "Red" },
	["Hydroponic Planter"] = { Type = "Hydroponic", Cost = 750000000000, Color = "Blue" },
	["Petal Planter"] = { Type = "Petal", Cost = 5000000000000 },
	["The Planter Of Plenty"] = { Type = "Plenty", Cost = 100000000000000 },
}

const PLANTER_SHOPS: { [string]: string? } = {
	["Red Clay"] = "RedHQ",
	["Heat-Treated"] = "RedHQ",
	["Blue Clay"] = "BlueHQ",
	Hydroponic = "BlueHQ",
	Petal = "Petal Shop",
}
for name, planter in Planters do
	Items[name] = {
		Category = "Eggs",
		Type = `{planter.Type}Planter`,
		Slot = "Planter",
		Shop = PLANTER_SHOPS[planter.Type] or "DapperPlanterShop",
		Cost = planter.Cost,
	}
end

--- "Slots 30" is buying hive slots until there are 30.
--- Everything in {} depends on the color
const ROUTE = {
	"Rake, Basic Boots, Backpack, Magnet, Vacuum, Belt Pocket, Canister, Helmet, Mega-Jug",
	"Pulsar, Compressor, Electro-Magnet, Brave Guard, Bomber Guard, Belt Bag, Parachute, Elite Barrel, Scissors",
	"Plastic Planter, Basic Sprinkler, Port-O-Hive, Honey Dipper, Hiking Boots, Propeller Hat, Slots 27, Elite Blue Guard, Elite Red Guard",
	"{Wand}Glider, Candy Planter, Slots 28, {Clay}, Mondo Belt Bag, Beekeeper's Boots, Beekeeper's Mask, Silver Soakers, Slots 30",
	"Bucko Guard, Riley Guard, Slots 31, Tacky Planter, Honeycomb Belt, {Mask}, Porcelain Dipper, Slots 34, Cobalt Guard, Crimson Guard",
	"Porcelain Port-O-Hive, Golden Gushers, Slots 38, Pesticide Planter, Petal Wand, Slots 42, {TopMask}, Diamond Drenchers, Slots 44",
	"Coconut Clogs, Petal Belt, Coconut Canister, Slots 46, The Supreme Saturator, Gummy Boots, {Planter}, Slots 49",
	"{Tool}, Slots 50, Petal Planter, Coconut Belt, The Planter Of Plenty",
}

const COLORS: { [string]: { [string]: string } } = {
	Blue = {
		Wand = "Bubble Wand, ",
		Mask = "Bubble Mask",
		TopMask = "Diamond Mask",
		Tool = "Tide Popper",
		Clay = "Blue Clay Planter",
		Planter = "Hydroponic Planter",
	},
	Red = {
		Wand = "Scythe, ",
		Mask = "Fire Mask",
		TopMask = "Demon Mask",
		Tool = "Dark Scythe",
		Clay = "Red Clay Planter",
		Planter = "Heat-Treated Planter",
	},
	White = {
		Wand = "",
		Mask = "Honey Mask",
		TopMask = "Gummy Mask",
		Tool = "Gummyballer",
		Clay = "Red Clay Planter",
		Planter = "Heat-Treated Planter",
	},
}

const Routes: { [string]: string } = {}
for color, names in COLORS do
	Routes[color] = string.gsub(table.concat(ROUTE, ", "), "{(%w+)}", names)
end

return {
	Items = Items,
	Planters = Planters,
	Routes = Routes,
}
