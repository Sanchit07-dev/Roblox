--!strict
export type Behavior = {
	id: string, room: string, category: string, title: string, difficulty: string, weight: number, minShift: number,
}

local Catalog = {}
local function entry(id: string, room: string, category: string, title: string, difficulty: string, weight: number, minShift: number?): Behavior
	return {id = id, room = room, category = category, title = title, difficulty = difficulty, weight = weight, minShift = minShift or 1}
end

Catalog.Behaviors = {
	entry("reception_clock", "Reception", "ClockTime", "Impossible clock", "Easy", 10),
	entry("reception_crt", "Reception", "TerminalError", "Corrupted audit terminal", "Easy", 10),
	entry("reception_chair", "Reception", "FurnitureShift", "Displaced waiting chair", "Easy", 8),
	entry("reception_art", "Reception", "PaintingChange", "Inverted landscape", "Medium", 9),
	entry("corridor_service", "MainCorridor", "DoorAjar", "Sealed service door ajar", "Easy", 10),
	entry("corridor_light", "MainCorridor", "FlickeringLight", "Amber fixture", "Medium", 9),
	entry("corridor_sign", "MainCorridor", "Records", "Incorrect route plate", "Medium", 10),
	entry("storage_box", "StorageRoom", "FurnitureShift", "Levitating archive box", "Easy", 12),
	entry("storage_cabinet", "StorageRoom", "FurnitureShift", "Displaced file cabinet", "Medium", 10),
	entry("storage_radio", "StorageRoom", "MissingObject", "Missing shelf radio", "Medium", 10),
	entry("break_chair", "BreakRoom", "FurnitureShift", "Chair on dining table", "Easy", 12),
	entry("break_calendar", "BreakRoom", "Records", "Impossible calendar date", "Medium", 11),
	entry("break_cup", "BreakRoom", "FurnitureShift", "Cup on the refrigerator", "Hard", 12, 6),
	entry("security_monitor", "SecurityOffice", "TerminalError", "Surveillance warning", "Easy", 11),
	entry("security_photo", "SecurityOffice", "PaintingChange", "Rotated employee portrait", "Hard", 12, 6),
	entry("security_log", "SecurityOffice", "Records", "Impossible shift entry", "Medium", 11),
	entry("restricted_cover", "Room13", "FurnitureShift", "Displaced covered chair", "Easy", 12),
	entry("restricted_device", "Room13", "FlickeringLight", "Energized electrical cabinet", "Medium", 12),
	entry("restricted_mark", "Room13", "PaintingChange", "Unexplained wall symbol", "Hard", 13, 6),
}
Catalog.Difficulty = {
	{ lastShift = 2, weights = { Easy = 1, Medium = 0, Hard = 0 } },
	{ lastShift = 5, weights = { Easy = 1, Medium = 0.7, Hard = 0 } },
	{ lastShift = math.huge, weights = { Easy = 0, Medium = 1, Hard = 0.29 } },
}

function Catalog.key(room: string, category: string): string
	return room .. "/" .. category
end

function Catalog.decode(key: string): (string?, string)
	local room, category = key:match("^([^/]+)/([^/]+)$")
	return room, category or key
end

function Catalog.categories(room: string): { [string]: boolean }
	local items = {}
	for _, def in ipairs(Catalog.Behaviors) do
		if def.room == room then items[def.category] = true end
	end
	return items
end

function Catalog.reportKey(room: unknown, category: unknown, shift: number, accessible: (string, number) -> boolean): (string?, string?)
	if category == "Normal" and room == nil then return "Normal", nil end
	if typeof(room) ~= "string" or not accessible(room, shift) then
		return nil, "Select an accessible investigation room."
	end
	if typeof(category) ~= "string" or not Catalog.categories(room)[category] then
		return nil, "Select a category available in that room."
	end
	return Catalog.key(room, category), nil
end

function Catalog.pick(shift: number, fraction: number, accessible: (string, number) -> boolean): Behavior?
	local tier = Catalog.Difficulty[#Catalog.Difficulty]
	for _, candidate in ipairs(Catalog.Difficulty) do
		if shift <= candidate.lastShift then tier = candidate; break end
	end
	local matches: { { def: Behavior, upper: number } } = {}
	local total = 0
	for _, def in ipairs(Catalog.Behaviors) do
		local factor = (tier.weights :: { [string]: number })[def.difficulty] or 0
		if factor > 0 and def.weight > 0 and shift >= def.minShift and accessible(def.room, shift) then
			total += def.weight * factor
			table.insert(matches, { def = def, upper = total })
		end
	end
	local draw = math.clamp(fraction, 0, 1) * total
	for _, match in ipairs(matches) do
		if draw <= match.upper then return match.def end
	end
	return nil
end

return Catalog
