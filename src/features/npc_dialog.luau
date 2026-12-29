const Types = require("@s/types")
const State = require("@s/state")
const Context = State.Context

const Services = require("@s/services")
const Player = Services.LocalPlayer
const WaitWhile = Services.WaitWhile

const Remotes = require("@s/remotes")
const Move = require("@s/movement").Move
const Dialog = require("@s/tasks/main/2.menus").Dialog

--- Walks to the npc and talks to it, the menus task goes through the dialog after this
return function(name: string, npc: Types.Npc): boolean
	const model = npc.Model
	const platform = if model then model:FindFirstChild("Platform") else nil

	if not model or not platform or not platform:IsA("BasePart") then
		return false
	end

	if not Move(platform.Position, name) then
		return false
	end

	Remotes.Button("NPCs", nil, Player, model)
	WaitWhile(function()
		return not Context.Cancelled and not Dialog.Visible
	end, 4)

	if Context.Cancelled then
		return false
	end

	if not Dialog.Visible then
		const console = assert(State.Console)
		console.Error("Failed to open", name, "dialog")
		return false
	end

	return true
end
