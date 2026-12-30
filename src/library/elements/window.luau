const Services = require("@s/services")
const TweenService = Services.TweenService
const UserInputService = Services.UserInputService

const CreateBar = require("@s/library/elements/bar")
const Utils = require("@s/library/utils")

const MIN_SCALE = 0.5
const MAX_SCALE = 2
const MARGIN = 8

--fingers need more space than a mouse
const GRIP_SIZE = if UserInputService.TouchEnabled then 28 else 20
const DOT_SIZE = 2
const DOT_GAP = 3
const DOT_ROWS = 3

const function clamp_size(viewport: Vector2, minimum_size: Vector2, size: Vector2): Vector2
	const max_width = math.max(120, viewport.X - 16)
	const max_height = math.max(120, viewport.Y - 16)
	const min_width = math.min(minimum_size.X, max_width)
	const min_height = math.min(minimum_size.Y, max_height)

	-- stylua: ignore
	return Vector2.new(
		math.clamp(size.X, min_width, max_width),
		math.clamp(size.Y, min_height, max_height)
	)
end

--- Keeps the window at the same place of the screen and fully visible
const function move_axis(position: number, size: number, old_size: number, viewport: number, old_viewport: number): number
	const center = position + old_size / 2
	const moved = if old_viewport > 0 then center * viewport / old_viewport else viewport / 2
	return math.max(MARGIN, math.min(moved - size / 2, viewport - size - MARGIN))
end

--- Dots in the corner that show where the window can be resized
const function add_dots(grip: Frame)
	for row = 1, DOT_ROWS do
		for column = 1, DOT_ROWS + 1 - row do
			const dot = Instance.new("Frame")
			dot.AnchorPoint = Vector2.new(1, 1)
			dot.BackgroundColor3 = Color3.new(1, 1, 1)
			dot.BackgroundTransparency = 0.4
			dot.BorderSizePixel = 0
			dot.Position = UDim2.new(
				1,
				-DOT_GAP - (column - 1) * (DOT_SIZE + DOT_GAP),
				1,
				-DOT_GAP - (row - 1) * (DOT_SIZE + DOT_GAP)
			)
			dot.Size = UDim2.fromOffset(DOT_SIZE, DOT_SIZE)
			dot.Parent = grip
		end
	end
end

type Options = {
	--- Size for a screen, used until the window is resized
	DefaultSize: ((viewport: Vector2) -> Vector2)?,
	OnSizeChanged: ((Vector2) -> ())?,
}

return function(
	window: GuiObject,
	title: string,
	viewport: ScreenGui,
	initial_size: Vector2,
	minimum_size: Vector2,
	options: Options?
)
	--what it should be, the screen can be too small for it
	local wanted_size = initial_size
	local expanded_size = clamp_size(viewport.AbsoluteSize, minimum_size, wanted_size)
	local screen_size = viewport.AbsoluteSize
	local resized = false
	local collapsed = false
	local scale = 1

	const ui_scale = Instance.new("UIScale")
	ui_scale.Parent = window

	const function window_size(): UDim2
		return UDim2.fromOffset(expanded_size.X, if collapsed then 25 else expanded_size.Y)
	end

	const default_size = if options then options.DefaultSize else nil
	const on_size_changed = if options then options.OnSizeChanged else nil
	window.Size = window_size()

	const resize = Instance.new("Frame")
	resize.AnchorPoint = Vector2.new(1, 1)
	resize.BackgroundTransparency = 1
	resize.Position = UDim2.fromScale(1, 1)
	resize.Size = UDim2.fromOffset(GRIP_SIZE, GRIP_SIZE)
	resize.ZIndex = 5
	add_dots(resize)
	resize.Parent = window

	const Bar, SetCollapsed = CreateBar(window, title, function(is_collapsed)
		collapsed = is_collapsed
		resize.Visible = not collapsed

		const tween = TweenService:Create(window, Utils.Tween10, {
			Size = window_size(),
		})

		tween:Play()
		return tween
	end)

	const function apply_size(): Vector2
		expanded_size = clamp_size(viewport.AbsoluteSize / scale, minimum_size, wanted_size)
		window.Size = window_size()

		-- stylua: ignore
		if on_size_changed then on_size_changed(expanded_size) end
		return expanded_size
	end

	const function SetSize(width: number, height: number): Vector2
		resized = true
		wanted_size = Vector2.new(width, height)
		wanted_size = apply_size()
		return wanted_size
	end

	const function SetScale(value: number)
		scale = math.clamp(value, MIN_SCALE, MAX_SCALE)
		ui_scale.Scale = scale
		apply_size()
		window.Position = Utils.CenteredPosition(viewport.AbsoluteSize, expanded_size * scale)
	end

	--phones rotate and windows of emulators can be small at first
	const connection = viewport:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		const new_screen = viewport.AbsoluteSize
		if new_screen.X <= 0 or new_screen.Y <= 0 or new_screen == screen_size then
			return
		end

		const old_screen, old_size = screen_size, expanded_size * scale
		screen_size = new_screen
		if default_size and not resized then
			wanted_size = default_size(new_screen)
		end

		const size = apply_size() * scale
		const position = window.Position
		window.Position = UDim2.fromOffset(
			move_axis(position.X.Offset, size.X, old_size.X, new_screen.X, old_screen.X),
			move_axis(position.Y.Offset, size.Y, old_size.Y, new_screen.Y, old_screen.Y)
		)
	end)
	window.Destroying:Once(function()
		connection:Disconnect()
	end)

	const drag = Instance.new("UIDragDetector")
	drag.ResponseStyle = Enum.UIDragDetectorResponseStyle.CustomOffset
	drag.Parent = resize

	local drag_start: Vector2
	local size_start: Vector2

	drag.DragStart:Connect(function(position: Vector2)
		drag_start = position
		size_start = expanded_size
	end)

	drag.DragContinue:Connect(function(position: Vector2)
		const size = size_start + (position - drag_start) / scale
		SetSize(size.X, size.Y)
	end)

	const function GetExpandedSize(): Vector2
		return expanded_size
	end

	return {
		Bar = Bar,
		SetCollapsed = SetCollapsed,

		SetSize = SetSize,
		SetScale = SetScale,
		GetExpandedSize = GetExpandedSize,
	}
end
