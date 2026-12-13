--!strict
local Building = {}

Building.Layout = {
	FloorY = 5, Height = 12,
	ReceptionWidth = 28, ReceptionDepth = 32,
	CorridorWidth = 13, CorridorLength = 309,
	WingWidth = 45, WingDepth = 47,
	NearDoor = 64, FarDoor = 264,
	DoorWidth = 8, DoorHeight = 8.5,
}
Building.Access = { Room13Shift = 5, DoorDistance = 10, DoorTravelSeconds = 0.48, DoorCooldown = 0.65 }
Building.Lighting = {
	Reception = {245, 227, 198}, Corridor = {196, 217, 235}, StorageRoom = {151, 183, 193},
	BreakRoom = {233, 209, 164}, SecurityOffice = {154, 218, 192}, Room13 = {191, 129, 126},
}

export type Zone = {
	id: string, number: string, label: string, short: string,
	x: number, z: number, width: number, depth: number, side: number, distance: number,
}

function Building.makeZones(layout: typeof(Building.Layout)): {Zone}
	local start = -layout.ReceptionDepth / 2
	local hallHalf = layout.CorridorWidth / 2
	local function wing(id: string, number: string, label: string, short: string, side: number, distance: number): Zone
		return { id = id, number = number, label = label, short = short, x = side * (hallHalf + layout.WingWidth / 2),
			z = start - distance, width = layout.WingWidth, depth = layout.WingDepth, side = side, distance = distance }
	end
	return {
		{ id = "Reception", number = "01", label = "Reception", short = "RECEPTION", x = 0, z = 0,
			width = layout.ReceptionWidth, depth = layout.ReceptionDepth, side = 0, distance = 0 },
		{ id = "MainCorridor", number = "02", label = "Main Corridor", short = "MAIN CORRIDOR", x = 0, z = start - layout.CorridorLength / 2,
			width = layout.CorridorWidth, depth = layout.CorridorLength, side = 0, distance = 0 },
		wing("StorageRoom", "03", "Storage Room", "STORAGE", -1, layout.FarDoor),
		wing("BreakRoom", "04", "Employee Break Room", "BREAK ROOM", -1, layout.NearDoor),
		wing("SecurityOffice", "05", "Security Office", "SECURITY", 1, layout.NearDoor),
		wing("Room13", "06", "Room 13", "ROOM 13", 1, layout.FarDoor),
	}
end

Building.Zones = Building.makeZones(Building.Layout)
Building.ById = {} :: { [string]: Zone }
for _, room in ipairs(Building.Zones) do
	Building.ById[room.id] = room
end

function Building.roomAt(x: number, z: number): Zone?
	for _, room in ipairs(Building.Zones) do
		if math.abs(x - room.x) <= room.width / 2 and math.abs(z - room.z) <= room.depth / 2 then
			return room
		end
	end
	return nil
end

function Building.isAccessible(id: string, shift: number): boolean
	return Building.ById[id] ~= nil and (id ~= "Room13" or shift >= Building.Access.Room13Shift)
end

return Building
