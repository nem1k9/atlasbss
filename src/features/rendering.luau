-- Turns off drawing the 3D world. The game and the menus go on, only the picture is gone.

const RunService = require("@s/services").RunService

local disabled = false

--- Returns why it didn't work
const function SetDisabled(value: boolean): string?
	--rendering that was never turned off doesn't need to be turned on
	if value == disabled then
		return nil
	end

	-- a new thread, so the identity of the caller doesn't change
	local ok, err = false, nil :: string?
	task.spawn(function()
		pcall(setthreadidentity, 8)
		ok, err = pcall(function()
			RunService:Set3dRenderingEnabled(not value)
		end)
	end)

	if ok then
		disabled = value
		return nil
	end
	return tostring(err)
end

return { SetDisabled = SetDisabled }
