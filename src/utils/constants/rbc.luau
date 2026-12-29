export type RBCItem = {
	read Name: string,
	read Rarity: string,
}

-- stylua: ignore
const UpgradeNames = {
	Legendary = {
		"Optimize", "Wifi", "Overclock", "The Cloud", "Corrupt", "Codec", "Bluetooth", "Fluid Simulation", "Bruteforce",
		"Pseudo-RNG", "Stack Overflow", "Reboot", "Multi-Core",
	},
	Epic = {
		"Autocomplete", "DDoS", "Inject", "beeBay", "Synchronize", "FOV", "Trojan", "Malware", "Proxy", "Demarcate", "Invert",
		"Base-15", "Respec: White", "Respec: Red", "Respec: Blue", "Refactor", "HDD", "Client-Side", "Network", "RGB",
		"Virtual Pet", "Torrent", "Bandwidth", "NFT", "Normalize", "Fission", "White Noise", "Furnace", "Pop-Up", "F5",
	},
	Rare = {
		"Monetize", "Expansion", "RAM", "GPU", "Router", "Dynamo", "Virus", "Blue Screen", "APM", "Outsource", "Commit",
		"SSD: Red", "SSD: Blue", "SSD: White", "Nullify", "VPN", "Crypto", "Subscribe", "Saturate", "Equalize", "Multithread",
	},
	Common = {
		"Iterate", "Botnet", "Overfit: White", "Overfit: Red", "Overfit: Blue", "Sharpen", "Defragment", "Homepage", "Credit",
	},
}

-- stylua: ignore
const BeeNames = {
	Event = {
		"Digital", "Bear", "Cobalt", "Crimson", "Festive", "Gummy", "Photon", "Puppy", "Tabby", "Vicious", "Windy",
	},
	Mythic = { "Buoyant", "Fuzzy", "Precise", "Spicy", "Tadpole", "Vector" },
	Legendary = { "Baby", "Carpenter", "Demon", "Diamond", "Lion", "Music", "Ninja", "Shy" },
	Epic = {
		"Bubble", "Bucko", "Commander", "Demo", "Exhausted", "Fire", "Frosty", "Honey", "Rage", "Riley", "Shocked",
	},
	Rare = { "Bomber", "Brave", "Bumble", "Cool", "Hasty", "Looker", "Rad", "Rascal", "Stubborn" },
	Common = { "Basic" },
}

const function list(groups: { [string]: { string } }): { RBCItem }
	const items: { RBCItem } = {}
	for _, rarity in { "Event", "Mythic", "Legendary", "Epic", "Rare", "Common" } do
		for _, name in groups[rarity] or {} do
			table.insert(items, { Name = name, Rarity = rarity })
		end
	end
	return items
end

const function key(prefix: string, name: string): string
	return prefix .. string.lower((string.gsub(name, "[^%w]", "")))
end

return {
	Upgrades = list(UpgradeNames),
	Bees = list(BeeNames),

	-- stylua: ignore start
	UpgradeID = function(name: string): string return key("rbc_upgrade_", name) end,
	BeeID = function(name: string): string return key("rbc_bee_", name) end,
	-- stylua: ignore end
}
