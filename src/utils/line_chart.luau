--!strict
--draws a line chart as png, there is no server that has to get the data for it

const WIDTH, HEIGHT = 640, 320
const LEFT, RIGHT, TOP, BOTTOM = 74, 16, 16, 28
const ROW = WIDTH // 2 + 1

--0 is the background
const GRID, TEXT, LINE, FILL = 1, 2, 3, 4
const PALETTE = string.char(
	-- stylua: ignore start
	0x1E,
	0x1F,
	0x22,
	0x3A,
	0x3C,
	0x42,
	0xC8,
	0xCA,
	0xD0,
	0xE5,
	0xA9,
	0x3B,
	0x4A,
	0x3C,
	0x24
	-- stylua: ignore end
)

--5x7 pixels, one number for each column
const FONT: { [string]: { number }? } = {
	["0"] = { 0x3E, 0x51, 0x49, 0x45, 0x3E },
	["1"] = { 0x00, 0x42, 0x7F, 0x40, 0x00 },
	["2"] = { 0x42, 0x61, 0x51, 0x49, 0x46 },
	["3"] = { 0x21, 0x41, 0x45, 0x4B, 0x31 },
	["4"] = { 0x18, 0x14, 0x12, 0x7F, 0x10 },
	["5"] = { 0x27, 0x45, 0x45, 0x45, 0x39 },
	["6"] = { 0x3C, 0x4A, 0x49, 0x49, 0x30 },
	["7"] = { 0x01, 0x71, 0x09, 0x05, 0x03 },
	["8"] = { 0x36, 0x49, 0x49, 0x49, 0x36 },
	["9"] = { 0x06, 0x49, 0x49, 0x29, 0x1E },
	[":"] = { 0x00, 0x36, 0x36, 0x00, 0x00 },
	["-"] = { 0x08, 0x08, 0x08, 0x08, 0x08 },
	["."] = { 0x00, 0x60, 0x60, 0x00, 0x00 },
	B = { 0x7F, 0x49, 0x49, 0x49, 0x36 },
	M = { 0x7F, 0x02, 0x0C, 0x02, 0x7F },
	N = { 0x7F, 0x04, 0x08, 0x10, 0x7F },
	O = { 0x3E, 0x41, 0x41, 0x41, 0x3E },
	Q = { 0x3E, 0x41, 0x51, 0x21, 0x5E },
	S = { 0x46, 0x49, 0x49, 0x49, 0x31 },
	T = { 0x01, 0x01, 0x7F, 0x01, 0x01 },
	d = { 0x38, 0x44, 0x44, 0x48, 0x7F },
	k = { 0x7F, 0x10, 0x28, 0x44, 0x00 },
	n = { 0x7C, 0x08, 0x04, 0x04, 0x78 },
	p = { 0x7C, 0x14, 0x14, 0x14, 0x08 },
	x = { 0x44, 0x28, 0x10, 0x28, 0x44 },
}

const crc_table: { number } = table.create(256)
for index = 0, 255 do
	local value = index
	for _ = 1, 8 do
		value = if bit32.band(value, 1) == 1
			then bit32.bxor(0xEDB88320, bit32.rshift(value, 1))
			else bit32.rshift(value, 1)
	end
	crc_table[index + 1] = value
end

const function chunk(kind: string, content: string): string
	const data = buffer.fromstring(kind .. content)
	local crc = 0xFFFFFFFF
	for index = 0, buffer.len(data) - 1 do
		const key = bit32.band(bit32.bxor(crc, buffer.readu8(data, index)), 0xFF)
		crc = bit32.bxor(crc_table[key + 1], bit32.rshift(crc, 8))
	end
	return string.pack(">I4", #content) .. kind .. content .. string.pack(">I4", bit32.bnot(crc))
end

--- zlib without compression
const function store(data: buffer): string
	const length = buffer.len(data)
	const parts = { "\x78\x01" }

	for start = 0, length - 1, 65535 do
		const size = math.min(65535, length - start)
		const last = if start + size >= length then 1 else 0
		table.insert(parts, string.pack("<BI2I2", last, size, 65535 - size))
		table.insert(parts, buffer.readstring(data, start, size))
	end

	local a, b = 1, 0
	for index = 0, length - 1 do
		a = (a + buffer.readu8(data, index)) % 65521
		b = (b + a) % 65521
	end

	table.insert(parts, string.pack(">I4", b * 65536 + a))
	return table.concat(parts)
end

--- `labels`: text for the left and right end of the time axis
return function(values: { number }, format: (number) -> string, labels: { string }): string
	const pixels = buffer.create(ROW * HEIGHT)

	const function set(x: number, y: number, color: number)
		if x < 0 or x >= WIDTH or y < 0 or y >= HEIGHT then
			return
		end

		const offset = y * ROW + 1 + x // 2
		const old = buffer.readu8(pixels, offset)
		const new = if x % 2 == 0 then bit32.band(old, 0x0F) + color * 16 else bit32.band(old, 0xF0) + color
		buffer.writeu8(pixels, offset, new)
	end

	const function write(text: string, x: number, y: number)
		for index = 1, #text do
			const columns = FONT[string.sub(text, index, index)]
			if columns then
				for column, bits in columns do
					for row = 0, 6 do
						if bit32.extract(bits, row) == 1 then
							set(x + (index - 1) * 6 + column - 1, y + row, TEXT)
						end
					end
				end
			end
		end
	end

	local highest = 0
	for _, value in values do
		highest = math.max(highest, value)
	end
	if highest <= 0 then
		highest = 1
	end

	const plot_width = WIDTH - LEFT - RIGHT
	const plot_height = HEIGHT - TOP - BOTTOM
	const bottom = TOP + plot_height

	const function get_y(value: number): number
		return bottom - math.round(math.clamp(value / highest, 0, 1) * plot_height)
	end

	const count = #values
	if count > 0 then
		local old_y = get_y(values[1])

		for x = 0, plot_width do
			const position = if count > 1 then x / plot_width * (count - 1) + 1 else 1
			const index = math.min(math.floor(position), count)
			const value = values[index]
			const y = get_y(value + ((values[index + 1] or value) - value) * (position - index))

			for fill = y, bottom do
				set(LEFT + x, fill, FILL)
			end
			for line = math.min(old_y, y) - 1, math.max(old_y, y) + 1 do
				set(LEFT + x, line, LINE)
			end
			old_y = y
		end
	end

	for step = 0, 4 do
		const y = bottom - math.round(plot_height * step / 4)
		for x = LEFT, WIDTH - RIGHT, 4 do
			set(x, y, GRID)
			set(x + 1, y, GRID)
		end

		const text = format(highest * step / 4)
		write(text, LEFT - 8 - #text * 6, y - 3)
	end

	write(labels[1], LEFT, HEIGHT - 16)
	write(labels[2], WIDTH - RIGHT - #labels[2] * 6, HEIGHT - 16)

	return "\x89PNG\r\n\x1a\n"
		.. chunk("IHDR", string.pack(">I4I4BBBBB", WIDTH, HEIGHT, 4, 3, 0, 0, 0))
		.. chunk("PLTE", PALETTE)
		.. chunk("IDAT", store(pixels))
		.. chunk("IEND", "")
end
