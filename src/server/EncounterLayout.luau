--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Building = require(ReplicatedStorage.BuildingConfig)
local Config = require(ReplicatedStorage.SessionConfig)
local Builder = require(script.Parent.RoomBuilder)

local Layout = {}
local tint = Builder.Palette
local floor = Building.Layout.FloorY

local function part(parent: Instance, name: string, size: Vector3, position: Vector3, color: Color3, solid: boolean?): Part
	return Builder.part(parent, name, size, CFrame.new(position), color, Enum.Material.Metal, solid)
end

local function prompt(anchor: BasePart, name: string, action: string, label: string, range: number, hold: number): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.Name, p.ActionText, p.ObjectText = name, action, label
	p.MaxActivationDistance, p.HoldDuration = range, hold
	p.RequiresLineOfSight, p.Enabled = false, false
	p.Parent = anchor
	return p
end

function Layout.build(building: any)
	local root = Instance.new("Folder")
	root.Name, root.Parent = "SurvivalFixtures", building.root
	local stations = {}
	for _, definition in ipairs({
		{ room = "StorageRoom", x = -16, z = -19, name = "Archive locker" },
		{ room = "StorageRoom", x = 12, z = 14, name = "Supply locker" },
		{ room = "BreakRoom", x = 16, z = 15, name = "Staff locker" },
		{ room = "SecurityOffice", x = -11, z = 12, name = "Security locker" },
		{ room = "Room13", x = -10, z = 14, name = "Isolation cabinet" },
	}) do
		local room = Building.ById[definition.room]
		local position = Vector3.new(room.x + definition.x, floor, room.z + definition.z)
		local locker = part(root, definition.name, Vector3.new(4.3, 6, 3.4), position + Vector3.new(0, 3, 0), tint.trim, true)
		-- The cabinet is a simple solid visual. Its one occupant is parked server-side
		-- with collision suspended and returned to the clear front approach.
		Builder.label(locker, Enum.NormalId.Back, "SHELTER\nONE PERSON", tint.green)
		local anchor = part(root, "Shelter approach", Vector3.one * 0.25, position + Vector3.new(0, 3, 2.2), tint.trim)
		anchor.Transparency = 1
		table.insert(stations, {
			prompt = prompt(anchor, "HidePrompt", "Hide", definition.name, Config.Hiding.Range, 0.25),
			anchor = anchor, inside = CFrame.lookAt(position + Vector3.new(0, 2.8, 0.9), position + Vector3.new(0, 2.8, 3)),
			outside = CFrame.new(position + Vector3.new(0, 3, 3.5)), room = definition.room,
		})
	end

	local south = Building.Layout.ReceptionDepth / 2
	local width, depth = 6.8, 8
	local center = Vector3.new(0, floor, south + depth / 2)
	part(root, "Exit floor", Vector3.new(width, 1, depth), center - Vector3.new(0, 0.5, 0), tint.concrete, true)
	part(root, "Exit ceiling", Vector3.new(width, 0.6, depth), center + Vector3.new(0, 8.3, 0), tint.trim, true)
	for _, side in ipairs({-1, 1}) do
		part(root, "Exit side wall", Vector3.new(0.55, 8, depth), center + Vector3.new(side * width / 2, 4, 0), tint.trim, true)
	end
	local endWall = part(root, "Emergency bulkhead", Vector3.new(width + 0.55, 8, 0.6), center + Vector3.new(0, 4, depth / 2), tint.metal, true)
	local exitLabel = Builder.label(endWall, Enum.NormalId.Front, "EVACUATION\nCLEAR TO EXIT", tint.green)
	local exitAnchor = part(root, "Exit check-in", Vector3.one * 0.25, center + Vector3.new(0, 3, 2.65), tint.trim)
	exitAnchor.Transparency = 1
	local exit = prompt(exitAnchor, "EscapePrompt", "Evacuate", "Emergency exit", Config.ObjectiveRange, Config.ExitSeconds)
	local reception = building.rooms.Reception
	local cover = reception["Exterior backing"] :: BasePart
	local gate = reception.OfficeDoor :: BasePart
	local marker = reception["Front entrance notice"] :: BasePart
	local gateLabel = marker.Display:FindFirstChildOfClass("TextLabel") :: TextLabel
	local gatePose = gate.CFrame

	local room = Building.ById.Room13
	local overridePosition = Vector3.new(room.x + 16, floor + 3.3, room.z - 14.9)
	local switch = part(root, "Emergency override", Vector3.new(1.5, 1.25, 0.45), overridePosition, tint.trim)
	Builder.label(switch, Enum.NormalId.Back, "OVERRIDE", tint.amber)
	local override = prompt(switch, "OverridePrompt", "Enable exit", "Room 13 emergency override", Config.ObjectiveRange, 0.85)
	local dossier = part(root, "Vale incident report", Vector3.new(7.2, 2.9, 0.15),
		Vector3.new(room.x + 13, floor + 5.9, room.z + 23.05), tint.paper)
	Builder.label(dossier, Enum.NormalId.Front, "E. VALE  /  FINAL ENTRY\nThe terminal began logging the night staff as discrepancies.", tint.ink)
	local note = part(root, "Meridian compliance bulletin", Vector3.new(6, 2.4, 0.15),
		Vector3.new(-11, floor + 6.7, -15.55), tint.trim)
	Builder.label(note, Enum.NormalId.Back, "MERIDIAN COMPLIANCE\nIf the clock reaches thirteen, use the Room 13 override.", tint.paper)

	local emergency = {}
	for _, distance in ipairs({14, 56, 108, 158, 208, 255, 292}) do
		local p = part(root, "Emergency guide lamp", Vector3.new(0.2, 1, 1.7),
			Vector3.new(-Building.Layout.CorridorWidth / 2 + 0.42, floor + 6.2, -south - distance), tint.trim)
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness, light.Enabled = tint.red, 15, 0.8, false
		light.Parent = p
		table.insert(emergency, { part = p, light = light })
	end

	local function setExit(open: boolean)
		cover.Transparency, cover.CanCollide = if open then 1 else 0, not open
		cover.CanQuery = not open
		gate.CanCollide, gate.CanQuery = not open, not open
		gate.CFrame = if open then gatePose * CFrame.new(-6.2, 0, 0) else gatePose
		gateLabel.Text = if open then "EMERGENCY EXIT\nEVACUATE HERE" else "EMERGENCY EXIT\nLOCKED"
		gateLabel.TextColor3 = if open then tint.green else tint.amber
		exit.Enabled = open
		exitLabel.Visible = open
	end
	setExit(false)

	local function setEmergency(active: boolean)
		for _, item in ipairs(emergency) do
			item.part.Material = if active then Enum.Material.Neon else Enum.Material.Metal
			item.part.Color = if active then tint.red else tint.trim
			item.light.Enabled = active
		end
	end

	return {
		stations = stations, override = override, overrideAnchor = switch, exit = exit, exitAnchor = exitAnchor,
		exitMinZ = south + 1.6, exitHalfWidth = width / 2, setExit = setExit, setEmergency = setEmergency,
	}
end

return Layout
