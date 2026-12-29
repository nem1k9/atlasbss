export type AmuletGroup = {
	--- Config ids start with this.
	Prefix: string,
	Title: string,
	--- Key in the player's data.
	Group: string,
	Tiers: boolean,
	Stats: { string },
}

const groups: { AmuletGroup } = {
	{
		Prefix = "amulet_kb",
		Title = "King Beetle Amulet",
		Group = "King Beetle",
		Tiers = false,
		-- stylua: ignore
		Stats = {
			"Convert Rate", "Bee Attack", "Red Bee Attack", "Blue Bee Attack",
			"Mushroom Field", "Blue Flower Field", "Clover Field", "Strawberry Field", "Bamboo Field",
		},
	},
	{
		Prefix = "amulet_snail",
		Title = "Shell Amulet",
		Group = "Shell",
		Tiers = true,
		-- stylua: ignore
		Stats = {
			"Goo", "Goo Conversion", "Honey From Tokens", "Bond From Battle", "Convert Amount", "Defense",
			"Pollen", "Tool Pollen", "White Pollen",
			"Stump Field", "Cactus Field", "Pineapple Patch", "Pumpkin Patch",
			"Dandelion Field", "Clover Field", "Spider Field", "Sunflower Field",
		},
	},
	{
		Prefix = "amulet_ant",
		Title = "Ant Amulet",
		Group = "Ant",
		Tiers = true,
		-- stylua: ignore
		Stats = {
			"Convert Rate", "Player Movespeed", "Critical Chance", "Critical Power", "Bee Attack",
			"Pollen", "White Pollen", "Red Pollen", "Blue Pollen",
		},
	},
}

return groups
