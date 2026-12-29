export type MonthlyReward = {
	read ID: string,
	read Planter: string,
	read Name: string,
	--- More than one field means that they have to be harvested in this order
	read Fields: { string },
	read Days: number,
}

--the server doesn't share these, they are from the wiki and the times are estimates
const Rewards: { readMonthlyReward } = {}

const function add(id: string, planter: string, name: string, fields: { string }, days: number)
	table.insert(Rewards, { ID = id, Planter = planter, Name = name, Fields = fields, Days = days })
end

add("plastic_swirled", "Plastic Planter", "Swirled Wax", { "Coconut Field" }, 30)
add("plastic_caustic", "Plastic Planter", "Caustic Wax", { "Rose Field" }, 30)

add("candy_swirled", "Candy Planter", "Swirled Wax", { "Cactus Field" }, 36)
add("candy_caustic", "Candy Planter", "Caustic Wax", { "Mountain Top Field" }, 36)
add("candy_glue", "Candy Planter", "Glue", { "Stump Field", "Stump Field", "Stump Field" }, 7)

add("red_clay_swirled", "Red Clay Planter", "Swirled Wax", { "Sunflower Field" }, 30)
add("red_clay_caustic", "Red Clay Planter", "Caustic Wax", { "Clover Field" }, 30)
add("red_clay_stingers", "Red Clay Planter", "Stingers", { "Clover Field", "Spider Field", "Cactus Field" }, 14)

add("blue_clay_swirled", "Blue Clay Planter", "Swirled Wax", { "Spider Field" }, 30)
add("blue_clay_caustic", "Blue Clay Planter", "Caustic Wax", { "Clover Field" }, 30)

add("tacky_swirled", "Tacky Planter", "Swirled Wax", { "Pumpkin Patch" }, 30)
add("tacky_caustic", "Tacky Planter", "Caustic Wax", { "Bamboo Field" }, 30)
add("tacky_loaded_dice", "Tacky Planter", "Loaded Dice", { "Mountain Top Field" }, 30)

--its caustic wax is only a chance without a cooldown
add("pesticide_swirled", "Pesticide Planter", "Swirled Wax", { "Strawberry Field" }, 36)
add(
	"pesticide_neonberries",
	"Pesticide Planter",
	"Neonberries",
	{ "Stump Field", "Mountain Top Field", "Coconut Field" },
	7
)

add("heat_swirled", "Heat-Treated Planter", "Swirled Wax", { "Blue Flower Field" }, 36)
add("heat_caustic", "Heat-Treated Planter", "Caustic Wax", { "Coconut Field" }, 36)
add("heat_loaded_dice", "Heat-Treated Planter", "Loaded Dice", { "Mushroom Field" }, 1)
add(
	"heat_red_extract",
	"Heat-Treated Planter",
	"Red Extract",
	{ "Mushroom Field", "Strawberry Field", "Rose Field", "Pepper Patch" },
	30
)
add("heat_enzymes", "Heat-Treated Planter", "Enzymes", { "Pineapple Patch", "Pineapple Patch", "Pineapple Patch" }, 30)

add("hydro_swirled", "Hydroponic Planter", "Swirled Wax", { "Mushroom Field" }, 36)
add("hydro_caustic", "Hydroponic Planter", "Caustic Wax", { "Coconut Field" }, 36)
add("hydro_loaded_dice", "Hydroponic Planter", "Loaded Dice", { "Blue Flower Field" }, 1)
add(
	"hydro_blue_extract",
	"Hydroponic Planter",
	"Blue Extract",
	{ "Blue Flower Field", "Bamboo Field", "Pine Tree Forest", "Stump Field" },
	30
)
add("hydro_oil", "Hydroponic Planter", "Oil", { "Sunflower Field", "Sunflower Field", "Sunflower Field" }, 30)

add("petal_swirled", "Petal Planter", "Swirled Wax", { "Strawberry Field" }, 30)
add("petal_caustic", "Petal Planter", "Caustic Wax", { "Dandelion Field" }, 30)

add("plenty_smoothie", "The Planter Of Plenty", "Super Smoothie", { "Bamboo Field" }, 30)

return Rewards
