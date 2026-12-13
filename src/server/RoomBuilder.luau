--!strict
local Builder = {}

Builder.Palette = {
	wall = Color3.fromRGB(113, 110, 98), concrete = Color3.fromRGB(83, 89, 89),
	trim = Color3.fromRGB(43, 48, 50), metal = Color3.fromRGB(85, 103, 106),
	wood = Color3.fromRGB(95, 69, 48), paper = Color3.fromRGB(211, 202, 170),
	ink = Color3.fromRGB(24, 33, 34), green = Color3.fromRGB(137, 214, 173),
	amber = Color3.fromRGB(223, 173, 109), red = Color3.fromRGB(197, 115, 111),
}

function Builder.part(parent: Instance, name: string, size: Vector3, pose: CFrame, color: Color3, material: Enum.Material, solid: boolean?): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Color, p.Material = name, size, pose, color, material
	p.Anchored, p.CanCollide, p.CanTouch = true, solid == true, false
	p.CanQuery = p.CanCollide
	p.CastShadow = p.CanCollide
	p.Parent = parent
	return p
end

function Builder.label(part: BasePart, face: Enum.NormalId, value: string, textColor: Color3, weight: number?): TextLabel
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Display"
	gui.Face = face
	gui.LightInfluence = weight or 0.35
	gui.CanvasSize = Vector2.new(600, 230)
	gui.Parent = part
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(0.94, 0.88)
	text.Position = UDim2.fromScale(0.03, 0.06)
	text.TextColor3 = textColor
	text.TextScaled, text.TextWrapped = true, true
	text.BackgroundTransparency = 1
	text.Text = value
	text.Font = Enum.Font.Code
	text.Parent = gui
	return text
end

function Builder.fixture(parent: Instance, x: number, y: number, z: number, tint: Color3, brightness: number, range: number): SurfaceLight
	local p = Builder.part(parent, "Fluorescent fixture", Vector3.new(4.8, .23, 2.2), CFrame.new(x, y, z), tint, Enum.Material.Neon)
	local light = Instance.new("SurfaceLight")
	light.Name = "Downlight"
	light.Face = Enum.NormalId.Bottom
	light.Color, light.Brightness, light.Range, light.Angle = tint, brightness, range, 125
	light.Shadows = false
	light.Parent = p
	return light
end

-- Props use local room coordinates. Narrative displays are static and contain no live camera feeds.
function Builder.dress(parent: Folder, id: string, origin: CFrame, refs: { [string]: Instance })
	local c = Builder.Palette
	local function p(name: string, w: number, h: number, d: number, x: number, y: number, z: number, color: Color3, m: Enum.Material?, solid: boolean?): Part
		return Builder.part(parent, name, Vector3.new(w,h,d), origin * CFrame.new(x,y,z), color, m or Enum.Material.SmoothPlastic, solid)
	end
	local function sign(name: string, value: string, x: number, y: number, z: number, w: number, h: number, color: Color3?): TextLabel
		return Builder.label(p(name,w,h,.11,x,y,z,c.trim), Enum.NormalId.Back, value, color or c.green)
	end

	if id == "StorageRoom" then
		for _, z in ipairs({-13, 12}) do
			local x = -12
			for _, dx in ipairs({-5.8, 5.8}) do
				for _, dz in ipairs({-1.4, 1.4}) do p("Shelf upright",.25,7,.25,x+dx,3.5,z+dz,c.metal,Enum.Material.Metal) end
			end
			for n = 0, 2 do
				local y = 1.1 + n*2.2
				p("Steel shelf",12,.26,3.3,x,y,z,c.metal,Enum.Material.Metal,true)
				for j = 0, 2 do
					if n == 0 or j ~= 1 then
						local box = p("Archive carton",2.1,1.35,2.3,x-4+j*4,y+.81,z,c.wood:Lerp(c.paper,.36+j*.1),Enum.Material.Cardboard)
						Builder.label(box, Enum.NormalId.Back, string.format("R-%02d", n*6+j+7), c.ink, .65)
						if z == -13 and n == 2 and j == 0 then refs.storage_box = box end
					end
				end
			end
		end
		local cab = p("Inventory cabinet",3.2,5.4,2.2,-16,2.7,2,c.metal,Enum.Material.Metal,true)
		Builder.label(cab,Enum.NormalId.Back,"FILES\nB–J",c.paper)
		refs.storage_cabinet = cab
		refs.storage_radio = p("Shelf radio",1.35,.67,.88,-11.9,3.76,12,c.trim,Enum.Material.Metal)
		p("Cleaning pail",.95,.8,.95,-17,.4,7,c.metal)
		p("Mop handle",.14,4,.14,-18,2,7,c.wood)
		sign("Inventory sheet","INVENTORY / NORTH SHELVES\nChecked 09 NOV • Unit C",6,5.2,-22.8,6,2.7)

	elseif id == "BreakRoom" then
		p("Dining table",9,.32,4.8,-1,3,1,c.wood,Enum.Material.Wood,true)
		for _, x in ipairs({-5,3}) do
			for _, z in ipairs({-.9,2.9}) do p("Table leg",.23,3,.23,x,1.5,z,c.trim,Enum.Material.Metal) end
		end
		for i, x in ipairs({-3.9,1.5}) do
			local chair = p("Dining chair",1.7,1.2,1.6,x,.75,5.4,c.metal,Enum.Material.Metal,true)
			local back = p("Chair back",1.7,1.35,.2,x,1.75,6.01,c.metal)
			if i == 1 then
				refs.break_chair = chair
				-- Attach the visible back to the anomaly-capable seat.
				back.Anchored = false
				back.Massless = true
				local weld = Instance.new("WeldConstraint")
				weld.Part0, weld.Part1, weld.Parent = chair, back, back
			end
		end
		p("Kitchen counter",13,3,2.9,3,1.5,-18,c.metal,Enum.Material.SmoothPlastic,true)
		local fridge = p("Refrigerator",3.3,6.3,2.8,12,3.15,-18,c.paper,Enum.Material.Metal,true)
		p("Refrigerator handle",.1,.9,.13,11.05,4.6,-16.55,c.trim)
		p("Microwave",2.1,1.3,1.45,5,3.65,-18,c.trim)
		p("Coffee maker",1.6,1.7,1.3,-1,3.85,-18,c.trim)
		p("Sink basin",3,.11,1.5,1.6,3.03,-17.85,c.ink,Enum.Material.Metal)
		p("Tap",.11,.74,.12,1.6,3.45,-18.7,c.metal,Enum.Material.Metal)
		p("Plate",1.17,.06,1.12,0,3.2,1,c.paper)
		refs.break_cup = p("Coffee cup",.46,.48,.46,1.5,3.4,1.4,c.paper)
		refs.break_fridge = fridge
		refs.break_calendar = sign("Wall calendar","NOVEMBER 1987\n09  10  11  12  13",0,6.8,-23.05,4.8,3.3,c.paper)
		sign("Employee photograph","MERIDIAN STAFF\nSUMMER 1987",9,7,-23.05,4.8,2.2,c.paper)
		local vending = p("Vending machine",4.2,6.4,2.6,-14,3.2,-17,c.trim,Enum.Material.Metal,true)
		Builder.label(vending,Enum.NormalId.Back,"MERIDIAN\nCOLA    35¢\nCHANGE ONLY",c.amber)

	elseif id == "SecurityOffice" then
		p("Security desk",12,3,4.1,6,1.5,-13,c.wood,Enum.Material.Wood,true)
		for number = 1, 3 do
			local cabinet = p("CRT shell",2.5,2.2,1.3,1.9+number*2.35,4.1,-14,c.metal)
			local monitor = p("Static surveillance screen",2.15,1.7,.13,1.9+number*2.35,4.17,-13.28,c.ink)
			local label = Builder.label(monitor,Enum.NormalId.Back,("CAM %02d\n▰   ▣   ▰\nSTANDBY"):format(number),c.green,.1)
			if number == 2 then refs.security_monitor = label end
		end
		local log = p("Security ledger",2.42,.12,1.45,2,3.09,-12,c.paper)
		refs.security_log = Builder.label(log,Enum.NormalId.Top,"LOG / SHIFT 04\n23:20 • ALL CLEAR",c.ink)
		p("Desk radio",1.6,.65,1.04,10,3.32,-12,c.trim)
		p("Electrical contactor",3.7,3,.7,17,5.2,-21.7,c.metal,Enum.Material.Metal)
		local files = p("Employee records cabinet",4.4,5.6,2.2,12,2.8,14,c.metal,Enum.Material.Metal,true)
		Builder.label(files,Enum.NormalId.Back,"EMPLOYEE\nI.D. RECORDS",c.paper)
		local portrait = p("Shift supervisor portrait",2.6,3.3,.15,-3,6.6,-22.9,c.wood)
		Builder.label(portrait,Enum.NormalId.Back,"●\n▲\nE. VALE",c.paper)
		refs.security_photo = portrait

	elseif id == "Room13" then
		p("Work desk",8,3,3.7,9,1.5,-10,c.wood,Enum.Material.Wood,true)
		p("Archived transfer papers",1.65,.06,1.2,8,3.1,-10,c.paper)
		p("Equipment panel",6,5.3,2.1,16,2.65,-17,c.trim,Enum.Material.Metal,true)
		local indicator = p("Inactive equipment meter",3.5,1.85,.15,16,3.65,-15.87,c.ink)
		refs.restricted_device = indicator
		refs.restricted_readout = Builder.label(indicator,Enum.NormalId.Back,"ISOLATED\n0.00 V",c.paper,.16)
		refs.restricted_cover = p("Covered chair",2.55,3.45,2.5,6,1.72,8,Color3.fromRGB(113,112,106),Enum.Material.Fabric,true)
		local relic = p("Sealed instrument case",4.8,2.5,3.3,15,1.25,7,c.trim,Enum.Material.Metal,true)
		Builder.label(relic,Enum.NormalId.Back,"MERIDIAN-R13\nLEAVE SEALED",c.red)
		sign("Restricted procedures","DO NOT ENERGIZE\nClearance required",6,6,-23.05,6,3,c.red)
		local mark = sign("Blank partition","◉\n△",0,6.7,-23.06,3.5,3,c.red)
		mark.Visible = false
		refs.restricted_mark = mark
	end
end

return Builder
