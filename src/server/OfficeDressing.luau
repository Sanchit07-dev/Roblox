--!strict
-- Original, non-colliding detail geometry inside the existing office footprint.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local config = require(ReplicatedStorage:WaitForChild("AtmosphereConfig") :: ModuleScript).Lighting

local OfficeDressing = {}
local trim = Color3.fromRGB(47, 51, 57)
local metal = Color3.fromRGB(109, 117, 115)
local brass = Color3.fromRGB(145, 116, 73)
local paper = Color3.fromRGB(209, 204, 183)
local plastic = Color3.fromRGB(142, 137, 116)

local function rgb(values: {number}): Color3
	return Color3.fromRGB(values[1], values[2], values[3])
end

function OfficeDressing.light()
	Lighting.ClockTime = config.ClockTime
	Lighting.Brightness = config.Brightness
	Lighting.Ambient = rgb(config.Ambient)
	Lighting.OutdoorAmbient = rgb(config.OutdoorAmbient)
	Lighting.ExposureCompensation = config.Exposure
	Lighting.FogColor = rgb(config.FogColor)
	Lighting.FogStart = config.FogStart
	Lighting.FogEnd = config.FogEnd
	Lighting.ShadowSoftness = 0.38
	Lighting.EnvironmentDiffuseScale = 0.35
	Lighting.EnvironmentSpecularScale = 0.25
end

local function prop(root: BasePart, name: string, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material, follows: boolean?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = root.CFrame * offset
	p.Color = color
	p.Material = material
	p.Anchored = not follows
	p.Massless = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Parent = root
	if follows then
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = root
		weld.Part1 = p
		weld.Parent = p
	end
	return p
end

local function sign(part: BasePart, face: Enum.NormalId, text: string, ink: Color3)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "PrintedNotice"
	gui.Face = face
	gui.CanvasSize = Vector2.new(420, 180)
	gui.LightInfluence = 0.65
	gui.Parent = part
	local label = Instance.new("TextLabel")
	label.Font = Enum.Font.Code
	label.TextScaled = true
	label.TextWrapped = true
	label.Size = UDim2.fromScale(0.92, 0.82)
	label.Position = UDim2.fromScale(0.04, 0.09)
	label.TextColor3 = ink
	label.BackgroundTransparency = 1
	label.Text = text
	label.Parent = gui
end

local function landscape(board: BasePart)
	local surface = Instance.new("SurfaceGui")
	surface.Name = "OriginalLandscape"
	surface.Face = Enum.NormalId.Left
	surface.CanvasSize = Vector2.new(600, 450)
	surface.LightInfluence = 0.35
	surface.Parent = board
	local image = Instance.new("Frame")
	image.Name = "Landscape"
	image.Size = UDim2.fromScale(0.86, 0.8)
	image.Position = UDim2.fromScale(0.07, 0.1)
	image.BackgroundColor3 = Color3.fromRGB(71, 94, 104)
	image.BorderSizePixel = 0
	image.ClipsDescendants = true
	image.Parent = surface
	local function shape(name: string, x: number, y: number, w: number, h: number, angle: number, color: Color3)
		local block = Instance.new("Frame")
		block.Name = name
		block.Position = UDim2.fromScale(x, y)
		block.Size = UDim2.fromScale(w, h)
		block.Rotation = angle
		block.BorderSizePixel = 0
		block.BackgroundColor3 = color
		block.Parent = image
		return block
	end
	local moon = shape("Moon", .7, .14, .12, .16, 0, Color3.fromRGB(202, 196, 156))
	local curve = Instance.new("UICorner")
	curve.CornerRadius = UDim.new(1, 0)
	curve.Parent = moon
	shape("Distant Ridge", .03, .43, .48, .72, 38, Color3.fromRGB(53, 65, 65))
	shape("Near Ridge", .48, .51, .62, .55, -25, Color3.fromRGB(43, 51, 52))
	shape("Water", 0, .77, 1, .28, 0, Color3.fromRGB(84, 109, 110))
end

function OfficeDressing.decorate(folder: Folder)
	local function root(name: string): BasePart
		return folder:FindFirstChild(name) :: BasePart
	end
	local desk, chair, cabinet = root("Desk"), root("OfficeChair"), root("FilingCabinet")
	local terminal, screen = root("TerminalBase"), root("TerminalScreen")
	local door, clock, lamp = root("OfficeDoor"), root("ClockFace"), root("CeilingLight")
	local floor, north, south, east, west = root("Floor"), root("NorthWall"), root("SouthWallTop"), root("EastWall"), root("WestWall")

	floor.Material = Enum.Material.Carpet
	north.Color = Color3.fromRGB(67, 70, 72)
	east.Color = north.Color
	west.Color = north.Color
	for _, side in ipairs({east, west}) do
		local face = if side == east then -.58 else .58
		prop(side, "Rubber skirting", Vector3.new(.12, .4, 31), CFrame.new(face, -5.73, 0), trim, Enum.Material.SmoothPlastic)
	end

	prop(desk, "Walnut worktop", Vector3.new(8.22, .2, 4.66), CFrame.new(0, 1.37, 0), Color3.fromRGB(109, 72, 49), Enum.Material.WoodPlanks)
	for row = 1, 2 do
		prop(desk, "Drawer front", Vector3.new(1.53, .53, .09), CFrame.new(2.8, 1.08-row*.64, 2.27), plastic, Enum.Material.Metal)
		prop(desk, "Drawer pull", Vector3.new(.43, .07, .12), CFrame.new(2.8, 1.08-row*.64, 2.36), trim, Enum.Material.Metal)
	end
	for index = 1, 3 do
		prop(desk, "Audit paperwork", Vector3.new(.82, .023, 1.1), CFrame.new(-2.65+.2*index, 1.49+.024*index, .5) * CFrame.Angles(0, .19*index, 0), paper, Enum.Material.SmoothPlastic)
	end
	prop(desk, "Manila folders", Vector3.new(1.08, .15, .92), CFrame.new(2.69, 1.55, .45) * CFrame.Angles(0, -.16, 0), Color3.fromRGB(150, 118, 76), Enum.Material.Cardboard)
	local mug = prop(desk, "Coffee mug", Vector3.new(.42, .42, .42), CFrame.new(-3.05, 1.7, -.89) * CFrame.Angles(0, 0, math.pi/2), Color3.fromRGB(135, 152, 147), Enum.Material.SmoothPlastic)
	mug.Shape = Enum.PartType.Cylinder
	local coffee = prop(mug, "Coffee", Vector3.new(.025, .31, .31), CFrame.new(.21, 0, 0), Color3.fromRGB(47, 30, 25), Enum.Material.SmoothPlastic)
	coffee.Shape = Enum.PartType.Cylinder
	prop(desk, "Employee badge", Vector3.new(.48, .03, .72), CFrame.new(-1.3, 1.49, 1.65) * CFrame.Angles(0, -.32, 0), Color3.fromRGB(152, 180, 159), Enum.Material.SmoothPlastic)

	prop(chair, "Padded backrest", Vector3.new(2.4, 1.48, .48), CFrame.new(0, .86, -.83) * CFrame.Angles(-.08, 0, 0), trim, Enum.Material.Fabric, true)
	prop(chair, "Chair support", Vector3.new(.36, 1.55, .36), CFrame.new(0, -.83, 0), metal, Enum.Material.Metal, true)
	for _, x in ipairs({-.99, .99}) do
		prop(chair, "Armrest", Vector3.new(.37, .2, 1.5), CFrame.new(x, .38, .14), trim, Enum.Material.SmoothPlastic, true)
	end
	for row = 1, 4 do
		local y = 2.25 - 1.46*(row-1)
		prop(cabinet, "Filing drawer", Vector3.new(2.25, 1.29, .09), CFrame.new(0, y, 1.26), metal, Enum.Material.Metal, true)
		prop(cabinet, "Card holder", Vector3.new(.42, .19, .06), CFrame.new(-.48, y+.19, 1.32), paper, Enum.Material.Metal, true)
		prop(cabinet, "Filing pull", Vector3.new(.57, .09, .12), CFrame.new(.25, y-.06, 1.34), trim, Enum.Material.Metal, true)
	end

	prop(terminal, "CRT shell", Vector3.new(2.62, 2.12, 1.38), CFrame.new(0, 1.05, -.51), plastic, Enum.Material.SmoothPlastic)
	prop(terminal, "Drive slot", Vector3.new(.68, .055, .06), CFrame.new(.6, .05, 1.03), trim, Enum.Material.SmoothPlastic)
	prop(terminal, "Power indicator", Vector3.new(.11, .08, .05), CFrame.new(-.94, .05, 1.03), Color3.fromRGB(93, 156, 105), Enum.Material.Neon)
	prop(desk, "Keyboard", Vector3.new(2.32, .125, .72), CFrame.new(0, 1.54, 1.34), Color3.fromRGB(153, 153, 131), Enum.Material.SmoothPlastic)
	for row = 1, 3 do
		prop(desk, "Keyboard key row", Vector3.new(1.92, .03, .09), CFrame.new(0, 1.62, .99+row*.16), trim, Enum.Material.SmoothPlastic)
	end
	prop(desk, "Power cable", Vector3.new(.075, .075, 1.62), CFrame.new(.6, 1.5, -1.58) * CFrame.Angles(0, .26, 0), trim, Enum.Material.SmoothPlastic)

	for _, y in ipairs({-1.8, .94}) do
		prop(door, "Recessed door panel", Vector3.new(4.35, 2.15, .06), CFrame.new(0, y, -.33), Color3.fromRGB(86, 64, 49), Enum.Material.WoodPlanks, true)
	end
	prop(door, "Handle plate", Vector3.new(.42, .76, .07), CFrame.new(-2.03, -.43, -.34), brass, Enum.Material.Metal, true)
	prop(door, "Lever handle", Vector3.new(.52, .09, .16), CFrame.new(-1.9, -.38, -.45), brass, Enum.Material.Metal, true)
	for i = 0, 11 do
		local a = i * math.pi/6
		local tick = CFrame.Angles(0, 0, a) * CFrame.new(0, 1.23, .173)
		prop(clock, "Clock index", Vector3.new(if i%3 == 0 then .077 else .045, .16, .036), tick, trim, Enum.Material.SmoothPlastic)
	end
	prop(lamp, "Fixture chassis", Vector3.new(6.5, .17, 3.4), CFrame.new(0, .16, 0), trim, Enum.Material.Metal)
	for _, z in ipairs({-1.56, 1.56}) do
		prop(lamp, "Fluorescent rail", Vector3.new(6.44, .24, .13), CFrame.new(0, -.1, z), metal, Enum.Material.Metal)
	end

	local corporate = prop(north, "Corporate sign", Vector3.new(5, 1.16, .07), CFrame.new(7, 2.35, .56), trim, Enum.Material.Metal)
	sign(corporate, Enum.NormalId.Back, "MERIDIAN RECORDS\nNIGHT AUDIT OFFICE", Color3.fromRGB(183, 205, 185))
	local warning = prop(west, "Shift 13 warning", Vector3.new(.07, 2.7, 2.65), CFrame.new(.57, .66, 7.5), paper, Enum.Material.SmoothPlastic)
	sign(warning, Enum.NormalId.Right, "SHIFT 13\nVERIFY THE ROOM\nBEFORE FILING", Color3.fromRGB(96, 43, 37))
	local grille = prop(west, "Ventilation grille", Vector3.new(.15, 1.46, 3.6), CFrame.new(.58, 3.6, 8.9), trim, Enum.Material.Metal)
	for i = 1, 5 do
		prop(grille, "Vent louvre", Vector3.new(.08, .055, 3.35), CFrame.new(.09, -.67+i*.22, 0), metal, Enum.Material.Metal)
	end
	local light = prop(south, "Emergency marker", Vector3.new(2.15, .25, .23), CFrame.new(0, -.58, -.63), rgb(config.EmergencyColor), Enum.Material.Neon)
	local glow = Instance.new("PointLight")
	glow.Color = rgb(config.EmergencyColor)
	glow.Brightness = config.EmergencyBrightness
	glow.Range = 12
	glow.Shadows = false
	glow.Parent = light
	landscape(root("OfficePainting"))
end

return OfficeDressing
