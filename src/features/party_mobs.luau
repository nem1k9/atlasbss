const Remotes = require("@s/remotes")
const State = require("@s/state")

const MODULES = { "LocalCogmowers", "LocalCogturrets", "LocalMechsquitos", "LocalMegaMechsquitos" }

export type PartyMob = {
	Name: string,
	Root: BasePart,
	Distance: number,
}

--- Robo Party robots, nearest first. They are drawn by the client and are not in workspace.Monsters.
return function(): { PartyMob }
	const pos = State.Root.Position
	const list: { PartyMob } = {}

	for _, name in MODULES do
		const module = (require :: any)((Remotes.LocalAnimation :: any)[name])
		--the game replaces this table when it cleans up, and there is none before the first robot
		const ok, instances = pcall(debug.getupvalue, module.Init, 1)
		if not ok or type(instances) ~= "table" then
			continue
		end

		for _, instance in instances :: { [any]: any } do
			const model = if type(instance) == "table" then rawget(instance, "Model") else nil
			const entity: any = if model then rawget(instance, "Entity") else nil
			if typeof(model) ~= "Instance" or not entity or not entity.Alive then
				continue
			end

			const mob_name = model.Name
			const root = if model:IsA("Model") then model.PrimaryPart else nil
			if root and model.Parent and string.find(mob_name, "Party ", 1, true) then
				table.insert(list, { Name = mob_name, Root = root, Distance = (root.Position - pos).Magnitude })
			end
		end
	end

	table.sort(list, function(a: PartyMob, b: PartyMob)
		return a.Distance < b.Distance
	end)
	return list
end
