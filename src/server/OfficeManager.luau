--!strict
--[[
	OfficeManager.luau
	Server-side environment controller for SHIFT 13: The Night Audit
	
	Responsible for:
	1. Generating or binding to the physical office environment in Workspace.
	2. Maintaining the pristine baseline state for all office props.
	3. Applying visual and physical environmental mutations for each anomaly category.
	4. Resetting the room cleanly between shifts.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local OfficeDressing = require(script.Parent.OfficeDressing)
local buildingConfig = require(ReplicatedStorage:WaitForChild("BuildingConfig") :: ModuleScript)
local lightingConfig = require(ReplicatedStorage:WaitForChild("AtmosphereConfig") :: ModuleScript).Lighting
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local OfficeManager = {}

-- Store references to office props
local officeFolder: Folder? = nil
local auditSpawn: SpawnLocation? = nil
type PropsTable = {
	Light: PointLight?,
	LightFixture: BasePart?,
	Door: BasePart?,
	Chair: BasePart?,
	Cabinet: BasePart?,
	ClockFace: BasePart?,
	MinuteHand: BasePart?,
	HourHand: BasePart?,
	Painting: BasePart?,
	PaintingImage: Decal?,
	TerminalScreen: BasePart?,
	TerminalText: TextLabel?,
	TerminalPrompt: ProximityPrompt?,
}

local props: PropsTable = {
	Light = nil,
	LightFixture = nil,
	Door = nil,
	Chair = nil,
	Cabinet = nil,
	ClockFace = nil,
	MinuteHand = nil,
	HourHand = nil,
	Painting = nil,
	PaintingImage = nil,
	TerminalScreen = nil,
	TerminalText = nil,
	TerminalPrompt = nil,
}

-- Baseline transforms and properties
local baseline = {
	ChairCFrame = CFrame.new(),
	DoorCFrame = CFrame.new(),
	PaintingCFrame = CFrame.new(),
	LightColor = Color3.fromRGB(table.unpack(buildingConfig.Lighting.Reception)),
	LightBrightness = lightingConfig.FluorescentBrightness,
	TerminalColor = Color3.fromRGB(20, 20, 25),
	TerminalScreenText = "AUDIT TERMINAL OS v1.03\nSTATUS: ONLINE\nSTANDBY FOR INPUT...",
	TerminalScreenColor = Color3.fromRGB(0, 255, 128),
}

local restoreBaseline: { () -> () } = {}
local clockConnection: RBXScriptConnection? = nil
local lightTween: Tween? = nil

local function rememberPart(part: BasePart?)
	if not part then
		return
	end
	local cf, color = part.CFrame, part.Color
	table.insert(restoreBaseline, function()
		part.CFrame = cf
		part.Color = color
	end)
end

-- Helper to safely create an anchored part
local function createPart(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cf
	part.Color = color
	part.Material = material
	part.Anchored = true
	part.CanCollide = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

-- Builds a retro atmospheric 1980s audit office if one doesn't exist
function OfficeManager.EnsureEnvironment(building: Folder): Folder
	if officeFolder and officeFolder.Parent == building then
		return officeFolder
	end
	table.clear(restoreBaseline)
	OfficeDressing.light()
	auditSpawn = nil
	local existing = building:FindFirstChild("Reception")
	if existing then
		assert(existing:IsA("Folder"), "Reception must be a Folder")
		officeFolder = existing
	else
		local folder = Instance.new("Folder")
		folder.Name = "Reception"
		folder.Parent = building
		officeFolder = folder

		local center = Vector3.new(0, buildingConfig.Layout.FloorY, 0)
		local roomWidth = buildingConfig.Layout.ReceptionWidth
		local roomLength = buildingConfig.Layout.ReceptionDepth
		local roomHeight = buildingConfig.Layout.Height

		-- Floor (Dark industrial carpet)
		createPart("Floor", Vector3.new(roomWidth, 1, roomLength), CFrame.new(center + Vector3.new(0, -0.5, 0)), Color3.fromRGB(35, 38, 45), Enum.Material.Fabric, folder)

		-- Ceiling
		createPart("Ceiling", Vector3.new(roomWidth, 1, roomLength), CFrame.new(center + Vector3.new(0, roomHeight, 0)), Color3.fromRGB(50, 52, 58), Enum.Material.SmoothPlastic, folder)

		-- North Wall (Behind desk)
		createPart("NorthWall", Vector3.new(roomWidth, roomHeight, 1), CFrame.new(center + Vector3.new(0, roomHeight / 2, -roomLength / 2)), Color3.fromRGB(60, 65, 72), Enum.Material.WoodPlanks, folder)

		-- South Wall (With entrance door opening)
		createPart("SouthWallLeft", Vector3.new(11, roomHeight, 1), CFrame.new(center + Vector3.new(-8.5, roomHeight / 2, roomLength / 2)), Color3.fromRGB(60, 65, 72), Enum.Material.WoodPlanks, folder)
		createPart("SouthWallRight", Vector3.new(11, roomHeight, 1), CFrame.new(center + Vector3.new(8.5, roomHeight / 2, roomLength / 2)), Color3.fromRGB(60, 65, 72), Enum.Material.WoodPlanks, folder)
		createPart("SouthWallTop", Vector3.new(6, 4, 1), CFrame.new(center + Vector3.new(0, roomHeight - 2, roomLength / 2)), Color3.fromRGB(60, 65, 72), Enum.Material.WoodPlanks, folder)

		-- West Wall
		createPart("WestWall", Vector3.new(1, roomHeight, roomLength), CFrame.new(center + Vector3.new(-roomWidth / 2, roomHeight / 2, 0)), Color3.fromRGB(60, 65, 72), Enum.Material.WoodPlanks, folder)

		-- East Wall
		createPart("EastWall", Vector3.new(1, roomHeight, roomLength), CFrame.new(center + Vector3.new(roomWidth / 2, roomHeight / 2, 0)), Color3.fromRGB(60, 65, 72), Enum.Material.WoodPlanks, folder)

		-- Main Ceiling Light Fixture
		local fixture = createPart("CeilingLight", Vector3.new(6, 0.4, 3), CFrame.new(center + Vector3.new(0, roomHeight - 0.3, 0)), Color3.fromRGB(240, 240, 230), Enum.Material.Neon, folder)
		local pLight = Instance.new("PointLight")
		pLight.Name = "Light"
		pLight.Color = baseline.LightColor
		pLight.Brightness = baseline.LightBrightness
		pLight.Range = 38
		pLight.Shadows = true
		pLight.Parent = fixture

		-- Desk
		createPart("Desk", Vector3.new(8, 3, 4.5), CFrame.new(center + Vector3.new(0, 1.5, -6)), Color3.fromRGB(80, 50, 30), Enum.Material.Wood, folder)

		-- Terminal Computer on Desk
		createPart("TerminalBase", Vector3.new(2.4, 0.4, 2), CFrame.new(center + Vector3.new(0, 3.2, -6)), Color3.fromRGB(160, 155, 140), Enum.Material.SmoothPlastic, folder)
		local terminalScreen = createPart("TerminalScreen", Vector3.new(2.2, 1.6, 0.3), CFrame.new(center + Vector3.new(0, 4.2, -5.6)), baseline.TerminalColor, Enum.Material.SmoothPlastic, folder)

		-- SurfaceGui on the screen
		local sGui = Instance.new("SurfaceGui")
		sGui.Name = "TerminalDisplay"
		sGui.Face = Enum.NormalId.Back
		sGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sGui.PixelsPerStud = 50
		sGui.Parent = terminalScreen

		local screenLabel = Instance.new("TextLabel")
		screenLabel.Name = "StatusText"
		screenLabel.Size = UDim2.new(1, 0, 1, 0)
		screenLabel.BackgroundColor3 = Color3.fromRGB(10, 12, 15)
		screenLabel.TextColor3 = baseline.TerminalScreenColor
		screenLabel.Font = Enum.Font.Code
		screenLabel.TextSize = 18
		screenLabel.TextWrapped = true
		screenLabel.Text = baseline.TerminalScreenText
		screenLabel.Parent = sGui

		-- Proximity Prompt for interaction
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "AuditPrompt"
		prompt.ActionText = "Audit Terminal"
		prompt.ObjectText = "File Shift Report"
		prompt.HoldDuration = 0.5
		prompt.UIOffset = Vector2.new(0, 46)
		prompt.MaxActivationDistance = 10
		prompt.RequiresLineOfSight = false
		prompt.Parent = terminalScreen

		-- Office Chair behind desk
		createPart("OfficeChair", Vector3.new(2.42, 0.52, 2.28), CFrame.new(center + Vector3.new(0, 1.75, -9.5)), Color3.fromRGB(30, 30, 35), Enum.Material.SmoothPlastic, folder)

		-- Filing Cabinet
		createPart("FilingCabinet", Vector3.new(2.5, 6, 2.5), CFrame.new(center + Vector3.new(-10, 3, -10)), Color3.fromRGB(100, 105, 110), Enum.Material.Metal, folder)

		-- Office Door (In South opening)
		createPart("OfficeDoor", Vector3.new(5.8, 8, 0.6), CFrame.new(center + Vector3.new(0, 4, roomLength / 2)), Color3.fromRGB(75, 45, 25), Enum.Material.Wood, folder)

		-- Wall Clock on North Wall
		createPart("ClockFace", Vector3.new(3, 3, 0.3), CFrame.new(center + Vector3.new(-9, 8.5, -roomLength / 2 + 0.6)), Color3.fromRGB(235, 235, 225), Enum.Material.SmoothPlastic, folder)
		createPart("MinuteHand", Vector3.new(0.2, 1.2, 0.1), CFrame.new(center + Vector3.new(-9, 8.8, -roomLength / 2 + 0.75)), Color3.fromRGB(20, 20, 20), Enum.Material.Metal, folder)
		createPart("HourHand", Vector3.new(0.25, 0.8, 0.1), CFrame.new(center + Vector3.new(-9, 8.6, -roomLength / 2 + 0.75)), Color3.fromRGB(20, 20, 20), Enum.Material.Metal, folder)

		-- Framed Wall Painting on East Wall
		createPart("OfficePainting", Vector3.new(0.3, 4.5, 6), CFrame.new(center + Vector3.new(roomWidth / 2 - 0.3, 7, 0)), Color3.fromRGB(120, 90, 50), Enum.Material.Wood, folder)
		-- Spawn Location inside the office
		local spawn = Instance.new("SpawnLocation")
		spawn.Name = "AuditSpawn"
		spawn.Size = Vector3.new(6, 0.5, 6)
		spawn.CFrame = CFrame.new(center + Vector3.new(0, 0.25, 6))
		spawn.Anchored = true
		spawn.CanCollide = false
		spawn.Transparency = 1
		spawn.Duration = 0
		spawn.Parent = folder
		OfficeDressing.decorate(folder)
	end

	-- Cache references
	local f = officeFolder :: Folder
	props.LightFixture = f:FindFirstChild("CeilingLight") :: BasePart?
	if props.LightFixture then
		props.Light = props.LightFixture:FindFirstChild("Light") :: PointLight?
	end
	props.Door = f:FindFirstChild("OfficeDoor") :: BasePart?
	props.Chair = f:FindFirstChild("OfficeChair") :: BasePart?
	props.Cabinet = f:FindFirstChild("FilingCabinet") :: BasePart?
	props.ClockFace = f:FindFirstChild("ClockFace") :: BasePart?
	props.MinuteHand = f:FindFirstChild("MinuteHand") :: BasePart?
	props.HourHand = f:FindFirstChild("HourHand") :: BasePart?
	props.Painting = f:FindFirstChild("OfficePainting") :: BasePart?
	if props.Painting then
		props.PaintingImage = props.Painting:FindFirstChild("ArtDecal") :: Decal?
	end
	props.TerminalScreen = f:FindFirstChild("TerminalScreen") :: BasePart?
	if props.TerminalScreen then
		props.TerminalPrompt = props.TerminalScreen:FindFirstChild("AuditPrompt") :: ProximityPrompt?
		local sGui = props.TerminalScreen:FindFirstChild("TerminalDisplay") :: SurfaceGui?
		if sGui then
			props.TerminalText = sGui:FindFirstChild("StatusText") :: TextLabel?
		end
	end

	local spawn = f:FindFirstChild("AuditSpawn")
	if spawn and spawn:IsA("SpawnLocation") then
		auditSpawn = spawn
	end

	if props.Chair then baseline.ChairCFrame = props.Chair.CFrame end
	if props.Door then baseline.DoorCFrame = props.Door.CFrame end
	if props.Painting then baseline.PaintingCFrame = props.Painting.CFrame end

	rememberPart(props.Chair)
	rememberPart(props.Cabinet)
	rememberPart(props.Door)
	rememberPart(props.Painting)
	rememberPart(props.ClockFace)
	rememberPart(props.MinuteHand)
	rememberPart(props.HourHand)
	rememberPart(props.LightFixture)
	rememberPart(props.TerminalScreen)

	local light, art, label = props.Light, props.PaintingImage, props.TerminalText
	if light then
		local enabled, color, brightness = light.Enabled, light.Color, light.Brightness
		table.insert(restoreBaseline, function()
			light.Enabled = enabled
			light.Color = color
			light.Brightness = brightness
		end)
	end
	if art then
		local color = art.Color3
		table.insert(restoreBaseline, function()
			art.Color3 = color
		end)
	end
	if label then
		local text, color, background = label.Text, label.TextColor3, label.BackgroundColor3
		table.insert(restoreBaseline, function()
			label.Text = text
			label.TextColor3 = color
			label.BackgroundColor3 = background
		end)
	end
	return f
end

function OfficeManager.GetSpawnLocation(): SpawnLocation?
	return auditSpawn
end

function OfficeManager.SetBaseline()
	if clockConnection then
		clockConnection:Disconnect()
		clockConnection = nil
	end
	if lightTween then
		lightTween:Cancel()
		lightTween:Destroy()
		lightTween = nil
	end
	for _, restore in ipairs(restoreBaseline) do
		restore()
	end
end

-- Mutates the environment based on the chosen anomaly category
function OfficeManager.ApplyAnomaly(anomalyId: string)
	-- Always clear previous state first
	OfficeManager.SetBaseline()

	if anomalyId == "Normal" then
		-- Intentionally normal
		return
	elseif anomalyId == "ClockTime" then
		local face, minute, hour = props.ClockFace, props.MinuteHand, props.HourHand
		if face and minute and hour then
			face.Color = Color3.fromRGB(255, 180, 180)
			local minuteOffset = face.CFrame:ToObjectSpace(minute.CFrame)
			local hourOffset = face.CFrame:ToObjectSpace(hour.CFrame)
			local angle = 0
			clockConnection = RunService.Heartbeat:Connect(function(dt: number)
				angle = (angle + dt * 720) % 720
				minute.CFrame = face.CFrame * CFrame.Angles(0, 0, math.rad(angle)) * minuteOffset
				hour.CFrame = face.CFrame * CFrame.Angles(0, 0, math.rad(-angle * 0.5)) * hourOffset
			end)
		end

	elseif anomalyId == "FurnitureShift" then
		-- Anomaly 2: Office chair levitates 3.5 studs into the air and rotates unnaturally
		if props.Chair then
			props.Chair.CFrame = baseline.ChairCFrame * CFrame.new(0, 3.5, 1) * CFrame.Angles(math.rad(35), math.rad(180), math.rad(-20))
			props.Chair.Color = Color3.fromRGB(60, 20, 20)
		end

	elseif anomalyId == "TerminalError" then
		-- Anomaly 3: Terminal display glitched with eerie warning and pulsing blood-red neon
		if props.TerminalScreen then
			props.TerminalScreen.Color = Color3.fromRGB(180, 0, 0)
		end
		if props.TerminalText then
			props.TerminalText.Text = "SYSTEM OVERRIDE\nSIGNAL LOST\nDO NOT TRUST YOUR MEMORY\nERROR CODE: 0x666_AUDIT"
			props.TerminalText.TextColor3 = Color3.fromRGB(255, 60, 60)
			props.TerminalText.BackgroundColor3 = Color3.fromRGB(40, 0, 0)
		end

	elseif anomalyId == "DoorAjar" then
		-- Anomaly 4: The office door has swung open 75 degrees into pitch black darkness
		if props.Door then
			-- Pivot door on its hinge
			local hingeOffset = CFrame.new(2.8, 0, 0)
			props.Door.CFrame = baseline.DoorCFrame * hingeOffset * CFrame.Angles(0, math.rad(75), 0) * hingeOffset:Inverse()
		end

	elseif anomalyId == "FlickeringLight" then
		-- Slow, smooth brightness changes with a steady amber tint.
		local light = props.Light
		if light then
			light.Color = Color3.fromRGB(255, 145, 65)
			light.Brightness = 1.5
			local tweenInfo = TweenInfo.new(2.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
			local tween = TweenService:Create(light, tweenInfo, { Brightness = 0.9 })
			lightTween = tween
			tween:Play()
		end
		if props.LightFixture then
			props.LightFixture.Color = Color3.fromRGB(255, 150, 75)
		end

	elseif anomalyId == "PaintingChange" then
		-- Anomaly 6: Wall Painting has flipped 180 degrees upside down with inverted color tint
		if props.Painting then
			props.Painting.CFrame = baseline.PaintingCFrame * CFrame.Angles(math.pi, 0, 0)
			props.Painting.Color = Color3.fromRGB(30, 0, 0)
		end
		if props.PaintingImage then
			props.PaintingImage.Color3 = Color3.fromRGB(255, 100, 100)
		end
	end
end

-- Get ProximityPrompt instance
function OfficeManager.GetTerminalPrompt(): ProximityPrompt?
	return props.TerminalPrompt
end

return OfficeManager
