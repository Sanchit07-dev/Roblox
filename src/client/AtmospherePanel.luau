--!strict
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local Panel = {}

export type Preferences = {
	ambient: number,
	effects: number,
	muted: boolean,
	reduced: boolean,
	quality: string,
	firstPerson: boolean,
	cameraMovement: boolean,
}

local green = Color3.fromRGB(154, 225, 181)
local ink = Color3.fromRGB(228, 238, 233)
local background = Color3.fromRGB(13, 23, 22)
local amber = Color3.fromRGB(245, 183, 94)
local red = Color3.fromRGB(240, 130, 125)

local function corner(gui: GuiObject)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 5)
	c.Parent = gui
end

local function button(parent: Instance, name: string, label: string): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.Font = Enum.Font.Code
	b.TextSize = 14
	b.TextColor3 = green
	b.Text = label
	b.BackgroundColor3 = Color3.fromRGB(25, 40, 36)
	b.BorderSizePixel = 0
	b.Selectable = true
	b.Parent = parent
	corner(b)
	return b
end

local function label(parent: Instance, text: string): TextLabel
	local l = Instance.new("TextLabel")
	l.Font = Enum.Font.Code
	l.TextColor3 = ink
	l.TextSize = 14
	l.Text = text
	l.BackgroundTransparency = 1
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.Parent = parent
	return l
end

local function constrain(gui: GuiObject, x: number, y: number)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(x, y)
	limit.Parent = gui
end

function Panel.mount(gui: ScreenGui, prefs: Preferences, qualityOrder: {string}, requestToggle: () -> (), changed: () -> ())
	local widgets = Instance.new("Frame")
	widgets.Name = "AtmosphereControls"
	widgets.AnchorPoint = Vector2.new(0.5, 1)
	widgets.Position = UDim2.new(0.5, 0, 1, if UserInputService.TouchEnabled then -108 else -69)
	widgets.Size = UDim2.new(0.94, 0, 0, 45)
	widgets.BackgroundTransparency = 1
	widgets.ZIndex = 3
	widgets.Parent = gui
	constrain(widgets, 660, 45)

	local flashlight = button(widgets, "FlashlightButton", "LIGHT OFF  --%")
	flashlight.Size = UDim2.fromOffset(172, 44)
	flashlight.Activated:Connect(requestToggle)
	local batteryTrack = Instance.new("Frame")
	batteryTrack.Name = "BatteryTrack"
	batteryTrack.Position = UDim2.new(0, 10, 1, -7)
	batteryTrack.Size = UDim2.new(1, -20, 0, 2)
	batteryTrack.BackgroundColor3 = Color3.fromRGB(59, 71, 68)
	batteryTrack.BorderSizePixel = 0
	batteryTrack.Parent = flashlight
	local batteryFill = Instance.new("Frame")
	batteryFill.Size = UDim2.fromScale(0, 1)
	batteryFill.BorderSizePixel = 0
	batteryFill.Parent = batteryTrack
	local settings = button(widgets, "SettingsButton", "SETTINGS")
	settings.AnchorPoint = Vector2.new(1, 0)
	settings.Position = UDim2.fromScale(1, 0)
	settings.Size = UDim2.fromOffset(100, 44)

	local overlay = Instance.new("Frame")
	overlay.Name = "SettingsOverlay"
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.BackgroundColor3 = Color3.fromRGB(7, 10, 12)
	overlay.BackgroundTransparency = 0.35
	overlay.Visible = false
	overlay.Active = true
	overlay.ZIndex = 9
	overlay.Parent = gui
	local window = Instance.new("Frame")
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.Position = UDim2.fromScale(0.5, 0.5)
	window.Size = UDim2.fromScale(0.94, 0.94)
	window.BackgroundColor3 = background
	window.Parent = overlay
	corner(window)
	constrain(window, 448, 488)
	local heading = label(window, "> AUDIT OPTIONS")
	heading.Position = UDim2.fromOffset(15, 7)
	heading.Size = UDim2.new(1, -30, 0, 33)
	heading.TextColor3 = green
	heading.TextSize = 18

	local scroller = Instance.new("ScrollingFrame")
	scroller.Name = "Options"
	scroller.Position = UDim2.fromOffset(12, 45)
	scroller.Size = UDim2.new(1, -24, 1, -107)
	scroller.BackgroundTransparency = 1
	scroller.BorderSizePixel = 0
	scroller.CanvasSize = UDim2.fromOffset(0, 0)
	scroller.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroller.ScrollingDirection = Enum.ScrollingDirection.Y
	scroller.ScrollBarThickness = 6
	scroller.Parent = window
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 5)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = scroller
	local readers: { () -> () } = {}
	local first: TextButton? = nil
	local rowCount = 0

	local function row(name: string): Frame
		rowCount += 1
		local frame = Instance.new("Frame")
		frame.Name = name
		frame.Size = UDim2.new(1, -9, 0, 44)
		frame.BackgroundTransparency = 1
		frame.LayoutOrder = rowCount
		frame.Parent = scroller
		return frame
	end

	local function option(name: string, value: () -> string, click: () -> ())
		local wrapper = row(name)
		local item = button(wrapper, name, "")
		item.Size = UDim2.fromScale(1, 1)
		item.Activated:Connect(click)
		table.insert(readers, function() item.Text = value() end)
		first = first or item
	end

	local function volume(name: string, read: () -> number, write: (number) -> ())
		local wrapper = row(name)
		local caption = label(wrapper, "")
		caption.Size = UDim2.new(1, -104, 1, 0)
		local minus = button(wrapper, "Decrease", "−")
		minus.AnchorPoint = Vector2.new(1, 0)
		minus.Position = UDim2.new(1, -50, 0, 0)
		minus.Size = UDim2.fromOffset(44, 44)
		local plus = button(wrapper, "Increase", "+")
		plus.AnchorPoint = Vector2.new(1, 0)
		plus.Position = UDim2.fromScale(1, 0)
		plus.Size = UDim2.fromOffset(44, 44)
		minus.Activated:Connect(function() write(math.clamp(read() - 0.1, 0, 1)); changed() end)
		plus.Activated:Connect(function() write(math.clamp(read() + 0.1, 0, 1)); changed() end)
		table.insert(readers, function() caption.Text = string.format("%s  %d%%", name, math.round(read() * 100)) end)
		first = first or minus
	end

	volume("AMBIENCE", function() return prefs.ambient end, function(value) prefs.ambient = value end)
	volume("SOUND EFFECTS", function() return prefs.effects end, function(value) prefs.effects = value end)
	option("Mute", function() return if prefs.muted then "AUDIO MUTED" else "AUDIO ENABLED" end, function() prefs.muted = not prefs.muted; changed() end)
	option("Graphics", function() return "GRAPHICS  " .. string.upper(prefs.quality) end, function()
		local index = table.find(qualityOrder, prefs.quality) or 1
		prefs.quality = qualityOrder[index % #qualityOrder + 1]
		changed()
	end)
	option("ReducedEffects", function() return if prefs.reduced then "REDUCED EFFECTS  ON" else "REDUCED EFFECTS  OFF" end, function() prefs.reduced = not prefs.reduced; changed() end)
	option("Camera", function() return if prefs.firstPerson then "CAMERA  FIRST PERSON" else "CAMERA  THIRD PERSON" end, function() prefs.firstPerson = not prefs.firstPerson; changed() end)
	option("CameraMotion", function() return if prefs.cameraMovement then "CAMERA MOVEMENT  ON" else "CAMERA MOVEMENT  OFF" end, function() prefs.cameraMovement = not prefs.cameraMovement; changed() end)

	local close = button(window, "CloseSettings", "DONE")
	close.Size = UDim2.new(1, -24, 0, 44)
	close.Position = UDim2.new(0, 12, 1, -52)
	close.Modal = true

	local function setOpen(open: boolean)
		if open and gui:GetAttribute("AuditMenuOpen") then
			return
		end
		gui:SetAttribute("SettingsOpen", open)
	end

	local function syncOpen()
		local open = gui:GetAttribute("SettingsOpen") == true
		overlay.Visible = open
		widgets.Visible = not open and gui:GetAttribute("AuditMenuOpen") ~= true
		if open and UserInputService:GetLastInputType().Name:find("Gamepad", 1, true) then
			GuiService.SelectedObject = first
		elseif not open and GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(overlay) then
			GuiService.SelectedObject = nil
		end
	end
	settings.Activated:Connect(function() setOpen(true) end)
	close.Activated:Connect(function() setOpen(false) end)
	gui:GetAttributeChangedSignal("SettingsOpen"):Connect(syncOpen)
	gui:GetAttributeChangedSignal("AuditMenuOpen"):Connect(syncOpen)
	syncOpen()

	return {
		toggleSettings = function() setOpen(not overlay.Visible) end,
		setOpen = setOpen,
		refresh = function()
			for _, read in ipairs(readers) do read() end
		end,
		setBattery = function(charge: number, enabled: boolean, threshold: number)
			local color = if charge == 0 then red elseif charge <= threshold then amber else green
			local state = if charge == 0 then "EMPTY" elseif enabled then "ON" else "OFF"
			local warning = if charge > 0 and charge <= threshold then "  LOW" else ""
			flashlight.Text = string.format("LIGHT %s  %d%%%s", state, charge, warning)
			flashlight.TextColor3 = color
			batteryFill.BackgroundColor3 = color
			batteryFill.Size = UDim2.fromScale(charge / 100, 1)
		end,
	}
end

return Panel
