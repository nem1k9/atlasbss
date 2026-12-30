--The last console lines for the website, with no game access so it can be tested

export type Entry = {
	read Number: number,
	read Time: number,
	read Level: string,
	read Text: string,
}

const MAX_ENTRIES = 200

local entries: { Entry } = {}
local count = 0
local status: string?

const function Add(level: string, text: string)
	count += 1
	table.insert(entries, { Number = count, Time = os.time(), Level = level, Text = text })
	if #entries > MAX_ENTRIES then
		table.remove(entries, 1)
	end
end

--- Everything after the entry with this number
const function Since(number: number): { Entry }
	const result = {}
	for _, entry in entries do
		if entry.Number > number then
			table.insert(result, entry)
		end
	end
	return result
end

const function SetStatus(text: string?)
	status = text
end

const function GetStatus(): string?
	return status
end

return {
	Add = Add,
	Since = Since,
	SetStatus = SetStatus,
	GetStatus = GetStatus,
}
