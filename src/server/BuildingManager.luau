--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Config = require(ReplicatedStorage:WaitForChild("BuildingConfig") :: ModuleScript)
local Builder = require(script.Parent.RoomBuilder)
local Doors = require(script.Parent.DoorService)
local Reception = require(script.Parent.OfficeManager)

local Building = {}
local generated: any = nil

function Building.ensure()
	if generated and generated.root.Parent == Workspace then return generated end
	assert(not Workspace:FindFirstChild("Shift13Building"), "Shift13Building is generated at runtime; remove any saved duplicate")
	local root = Instance.new("Folder")
	root.Name = "Shift13Building"
	local doorsFolder = Instance.new("Folder")
	doorsFolder.Name, doorsFolder.Parent = "Doors", root
	local doors = Doors.start(Config.Access)
	local L = Config.Layout
	local p = Builder.Palette
	local floorY, roomHeight, wallThickness = L.FloorY, L.Height, .65
	local halfHall = L.CorridorWidth / 2
	local startZ, endZ = -L.ReceptionDepth / 2, -L.ReceptionDepth / 2 - L.CorridorLength
	local refs: { [string]: Instance } = {}
	local rooms: { [string]: Folder } = {}
	local function part(parent: Instance,name: string,w: number,h: number,d: number,x: number,y: number,z: number,color: Color3, material: Enum.Material, solid: boolean?): Part
		return Builder.part(parent,name,Vector3.new(w,h,d),CFrame.new(x,y,z),color,material,solid)
	end
	local function wall(parent: Instance, name: string, w: number, h: number, d: number, x: number, y: number, z: number): Part
		return part(parent,name,w,h,d,x,y,z,p.wall,Enum.Material.Concrete,true)
	end
	local function plaque(parent: Instance,name: string,text: string,w: number,h: number,x: number,y: number,z: number,face: Enum.NormalId,color: Color3?): TextLabel
		local board = part(parent,name,w,h,.12,x,y,z,p.trim,Enum.Material.Metal)
		return Builder.label(board,face,text,color or p.green)
	end

	local reception = Reception.EnsureEnvironment(root)
	rooms.Reception = reception
	-- Keep the original wall as a guide for trim and signage. Real jambs frame the corridor opening.
	local original = reception:FindFirstChild("NorthWall") :: BasePart
	original.Transparency, original.CanCollide, original.CanQuery, original.CanTouch = 1, false, false, false
	local span = (L.ReceptionWidth - L.CorridorWidth) / 2
	for _, side in ipairs({-1,1}) do
		wall(reception,"Corridor jamb",span,roomHeight,wallThickness,side*(halfHall+span/2),floorY+roomHeight/2,startZ)
	end
	wall(reception,"Corridor lintel",L.CorridorWidth,roomHeight-L.DoorHeight,wallThickness,0,
		floorY+(roomHeight+L.DoorHeight)/2,startZ)
	-- The ground-floor entrance and future exit are visible, sealed scenery.
	wall(reception,"Exterior backing",6,8.1,.3,0,floorY+4.05,L.ReceptionDepth/2+.46)
	plaque(reception,"Front entrance notice","ENTRANCE / SEALED AFTER HOURS",4.7,.75,0,floorY+7,L.ReceptionDepth/2-.42,Enum.NormalId.Front,p.amber)
	plaque(reception,"Future exit notice","EMERGENCY EXIT\nOUT OF SERVICE",4.9,1.4,-9,floorY+6,L.ReceptionDepth/2-.53,Enum.NormalId.Front,p.red)
	part(reception,"Employee sign-in book",1.55,.11,1.05,2,floorY+3.11,-4.4,p.paper,Enum.Material.SmoothPlastic)
	plaque(reception,"Notice board","MERIDIAN RECORDS\nReturn to Reception to file your audit.",6,2.3,8,floorY+6,startZ+.45,Enum.NormalId.Back)
	for _, z in ipairs({4,8,12}) do
		local cushion = part(reception,"Waiting chair",2.03,.32,2,10,floorY+1.15,z,p.metal,Enum.Material.Fabric,true)
		local frame = part(reception,"Waiting chair frame",1.77,1,.17,10,floorY+.5,z+.6,p.trim,Enum.Material.Metal)
		local back = part(reception,"Waiting chair back",2.03,1.44,.23,10,floorY+2.1,z+.89,p.metal,Enum.Material.Fabric)
		for _, detail in ipairs({frame,back}) do
			detail.Anchored, detail.Massless = false, true
			local weld=Instance.new("WeldConstraint")
			weld.Part0,weld.Part1,weld.Parent = cushion,detail,detail
		end
		if z==8 then refs.reception_chair = cushion end
	end

	for _, zone in ipairs(Config.Zones) do
		if zone.id ~= "Reception" then
			local room = Instance.new("Folder")
			room.Name, room.Parent = zone.id, root
			rooms[zone.id] = room
			local carpet = (zone.id == "MainCorridor" or zone.id == "SecurityOffice")
			local ceramic = zone.id == "BreakRoom"
			local surface = if carpet then Enum.Material.Carpet elseif ceramic then Enum.Material.CeramicTiles else Enum.Material.Concrete
			part(room,"Floor",zone.width,1,zone.depth,zone.x,floorY-.5,zone.z,p.concrete,surface,true)
			part(room,"Ceiling",zone.width,.6,zone.depth,zone.x,floorY+roomHeight+.3,zone.z,p.wall,Enum.Material.Concrete,true)
			if zone.side ~= 0 then
				local outerX = zone.x+zone.side*(zone.width/2)
				wall(room,"Exterior wall",wallThickness,roomHeight,zone.depth+wallThickness,outerX,floorY+roomHeight/2,zone.z)
				for _, direction in ipairs({-1,1}) do
					wall(room,"Wing partition",zone.width,roomHeight,wallThickness,zone.x,floorY+roomHeight/2,zone.z+direction*zone.depth/2)
				end
				local colors = Config.Lighting[zone.id]
				local tint = Color3.fromRGB(table.unpack(colors))
				Builder.fixture(room,zone.x-8,floorY+roomHeight-.19,zone.z-10,tint,.79,30)
				Builder.fixture(room,zone.x+8,floorY+roomHeight-.19,zone.z+10,tint,if zone.id=="Room13" then .45 else .77,30)
				Builder.dress(room,zone.id,CFrame.new(zone.x,floorY,zone.z),refs)
			end
		end
		local room = rooms[zone.id]
		room:SetAttribute("RoomId",zone.id)
		room:SetAttribute("DisplayName",zone.label)
		room:SetAttribute("Center",Vector3.new(zone.x,floorY+roomHeight/2,zone.z))
		room:SetAttribute("Bounds",Vector3.new(zone.width,roomHeight,zone.depth))
		room:SetAttribute("UnlockShift",if zone.id=="Room13" then Config.Access.Room13Shift else 1)
	end

	local corridor = rooms.MainCorridor
	for _, side in ipairs({-1,1}) do
		local wallX = side*halfHall
		local edge = startZ
		for _, d in ipairs({L.NearDoor,L.FarDoor}) do
			local zone
			for _, candidate in ipairs(Config.Zones) do
				if candidate.side==side and candidate.distance==d then zone=candidate; break end
			end
			assert(zone,"Missing corridor wing")
			local z = startZ-d
			local nearZ, farZ = z+L.DoorWidth/2, z-L.DoorWidth/2
			wall(corridor,"Corridor partition",wallThickness,roomHeight,edge-nearZ,wallX,floorY+roomHeight/2,(edge+nearZ)/2)
			wall(corridor,"Door header",wallThickness,roomHeight-L.DoorHeight,L.DoorWidth,wallX,floorY+(roomHeight+L.DoorHeight)/2,z)
			local anchor = part(doorsFolder,zone.id.." lintel",.28,1.35,L.DoorWidth,wallX-side*.46,floorY+L.DoorHeight+.68,z,p.trim,Enum.Material.Metal)
			Builder.label(anchor,if side==1 then Enum.NormalId.Left else Enum.NormalId.Right,zone.number.." / "..zone.short,if zone.id=="Room13" then p.red else p.paper)
			local panel = part(doorsFolder,zone.id.." door",.55,L.DoorHeight+.06,L.DoorWidth-.035,wallX,floorY+L.DoorHeight/2,z,p.metal,Enum.Material.Metal,true)
			panel:SetAttribute("RoomId",zone.id)
			local usePoint = part(doorsFolder,zone.id.." interaction",.25,.25,.25,wallX,floorY+3.55,z,p.trim,Enum.Material.SmoothPlastic)
			usePoint.Transparency = 1
			doors.add(panel,usePoint,zone.id,zone.label)
			edge = farZ
		end
		wall(corridor,"Far corridor partition",wallThickness,roomHeight,edge-endZ,wallX,floorY+roomHeight/2,(edge+endZ)/2)
	end

	wall(corridor,"Sealed corridor end",L.CorridorWidth+wallThickness,roomHeight,wallThickness,0,floorY+roomHeight/2,endZ)
	plaque(corridor,"Exit indicator","EMERGENCY EXIT / SEALED",6.5,1,0,floorY+8,endZ+.45,Enum.NormalId.Back,p.amber)
	local hallTint = Color3.fromRGB(table.unpack(Config.Lighting.Corridor))
	for d=19,L.CorridorLength-10,27 do
		local light = Builder.fixture(corridor,0,floorY+roomHeight-.18,startZ-d,hallTint,if d%2==0 then 1.05 else .82,32)
		if d >= L.CorridorLength*.35 and not refs.corridor_light then refs.corridor_light = light end
	end

	for _, direction in ipairs({1,-1}) do
		for d=23,L.CorridorLength-12,35 do
			part(corridor,"Protective wall rail",.16,.26,12,direction*(halfHall-.39),floorY+2.36,startZ-d,p.trim,Enum.Material.Metal)
		end
	end
	local phone = part(corridor,"Wall phone",.7,1.46,.74,-halfHall+.65,floorY+4.6,startZ-25,p.trim,Enum.Material.SmoothPlastic)
	Builder.label(phone,Enum.NormalId.Right,"LINE 02",p.paper)
	local electrical = part(corridor,"Fuse panel",.5,2.6,2.16,halfHall-.55,floorY+5.4,startZ-37,p.metal,Enum.Material.Metal)
	Builder.label(electrical,Enum.NormalId.Left,"440 V\nMAINT.",p.amber)
	local vent = part(corridor,"Air return",.16,1.22,4,halfHall-.49,floorY+7.09,startZ-31,p.trim,Enum.Material.Metal)
	for i=1,4 do part(vent,"Vent louvre",.12,.045,3.7,vent.Position.X-.12,vent.Position.Y-.42+i*.17,vent.Position.Z,p.metal,Enum.Material.Metal) end
	local serviceZ = startZ-112
	local service = part(corridor,"Sealed service hatch",.18,6,3.7,-halfHall+.49,floorY+3,serviceZ,p.trim,Enum.Material.Metal)
	Builder.label(service,Enum.NormalId.Right,"SERVICE HATCH\nSEALED",p.paper)
	refs.corridor_service = service
	local directionZ = startZ-L.NearDoor-20
	local route = part(corridor,"Return route plate",.13,1.19,7.1,halfHall-.43,floorY+6.25,directionZ,p.trim,Enum.Material.Metal)
	refs.corridor_sign = Builder.label(route,Enum.NormalId.Left,"RECEPTION →\nRETURN TO AUDIT TERMINAL",p.green)

	local function directory(parent: Folder,x: number,z: number,face: Enum.NormalId)
		plaque(parent,"Building directory",
			"MERIDIAN / FLOOR 01\n03 STORAGE     │ 02 │     06 ROOM 13\n04 BREAK ROOM │ HALL │ 05 SECURITY\n01 RECEPTION / AUDIT TERMINAL",
			9.4,4.2,x,floorY+6.5,z,face,p.paper)
	end
	directory(reception,-8,L.ReceptionDepth/2-.54,Enum.NormalId.Front)
	local security = Config.ById.SecurityOffice
	directory(rooms.SecurityOffice,security.x+8,security.z+security.depth/2-.43,Enum.NormalId.Front)
	doors.setShift(0)
	root.Parent = Workspace
	generated = { root = root, rooms = rooms, props = refs, doors = doors, spawn = Reception.GetSpawnLocation(), prompt = Reception.GetTerminalPrompt() }
	return generated
end

return Building
