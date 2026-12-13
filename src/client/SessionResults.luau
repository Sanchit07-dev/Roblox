--!strict
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

type Result = {
	shift: number, escaped: boolean, duration: number, replayIn: number,
	totals: { shifts: number, correct: number, incorrect: number, missed: number, earned: number, survived: number },
	players: { { name: string, status: string } },
}

local Panel = {}
function Panel.mount(gui: ScreenGui, replay: (number) -> ())
	local overlay = Instance.new("Frame")
	overlay.Name = "SessionResult"
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.BackgroundColor3 = Color3.fromRGB(8, 15, 16)
	overlay.BackgroundTransparency = 0.18
	overlay.ZIndex, overlay.Visible, overlay.Active = 15, false, true
	overlay.Parent = gui

	local window = Instance.new("Frame")
	window.Name = "Debrief"
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.Position, window.Size = UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.93, 0.94)
	window.BackgroundColor3 = Color3.fromRGB(16, 28, 29)
	window.BorderSizePixel = 0
	window.Parent = overlay
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(520, 500)
	limit.Parent = window
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = window

	local function label(name: string, parent: Instance, fontSize: number): TextLabel
		local item = Instance.new("TextLabel")
		item.Name, item.Font, item.TextSize = name, Enum.Font.Code, fontSize
		item.BackgroundTransparency = 1
		item.TextColor3 = Color3.fromRGB(210, 227, 220)
		item.TextWrapped = true
		item.TextXAlignment = Enum.TextXAlignment.Left
		item.Parent = parent
		return item
	end

	local heading = label("Outcome", window, 22)
	heading.Position, heading.Size = UDim2.fromOffset(16, 9), UDim2.new(1, -32, 0, 32)
	local scroller = Instance.new("ScrollingFrame")
	scroller.Name = "Summary"
	scroller.Position, scroller.Size = UDim2.fromOffset(16, 48), UDim2.new(1, -32, 1, -110)
	scroller.BackgroundTransparency = 1
	scroller.BorderSizePixel = 0
	scroller.CanvasSize = UDim2.fromOffset(0, 0)
	scroller.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroller.ScrollBarThickness = 5
	scroller.ScrollingDirection = Enum.ScrollingDirection.Y
	scroller.Parent = window
	local body = label("Records", scroller, 15)
	body.Size = UDim2.new(1, -10, 0, 0)
	body.AutomaticSize, body.TextYAlignment = Enum.AutomaticSize.Y, Enum.TextYAlignment.Top

	local replayButton = Instance.new("TextButton")
	replayButton.Name = "Replay"
	replayButton.Size, replayButton.Position = UDim2.new(1, -32, 0, 44), UDim2.new(0, 16, 1, -53)
	replayButton.BackgroundColor3 = Color3.fromRGB(31, 70, 55)
	replayButton.TextColor3 = Color3.fromRGB(194, 241, 208)
	replayButton.Font, replayButton.TextSize = Enum.Font.Code, 16
	replayButton.Modal, replayButton.Selectable = true, true
	replayButton.Parent = window
	local replayCorner = Instance.new("UICorner")
	replayCorner.CornerRadius = UDim.new(0, 5)
	replayCorner.Parent = replayButton

	local currentId: number? = nil
	local canReplay = false
	replayButton.Activated:Connect(function()
		if currentId and canReplay then replay(currentId) end
	end)

	return function(stage: string, id: number, threat: number, level: string, result: Result?)
		overlay.Visible = result ~= nil
		gui:SetAttribute("SessionResultOpen", result ~= nil)
		currentId = if result then id else nil
		if not result then
			canReplay = false
			if GuiService.SelectedObject == replayButton then GuiService.SelectedObject = nil end
			return
		end
		local high = stage == "Victory"
		heading.Text = if high then "EVACUATION COMPLETE" else "SHIFT FAILED"
		heading.TextColor3 = if high then Color3.fromRGB(163, 231, 186) else Color3.fromRGB(253, 166, 147)
		local count = 0
		local roster = {}
		for _, player in ipairs(result.players) do
			if player.status == "Escaped" then count += 1 end
			local status = if player.status == "Alive" then "Did not escape" else player.status
			table.insert(roster, player.name .. "  /  " .. status)
		end
		local totals = result.totals
		body.Text = string.format(
			"%s\nShift %02d / 13  •  %d audits complete\nCorrect %d   Incorrect %d   Missed %d\nTeam Evidence earned %d\nEncounters survived %d   Escaped %d\nFinal threat %d%%  /  %s\nSession time %d:%02d\n\n%s",
			if result.escaped then "You escaped." else "You did not escape.",
			result.shift, totals.shifts, totals.correct, totals.incorrect, totals.missed, totals.earned,
			totals.survived, count, threat, string.upper(level), math.floor(result.duration / 60), result.duration % 60,
			table.concat(roster, "\n"))
		canReplay = result.replayIn == 0
		replayButton.Text = if canReplay then "REPLAY" else string.format("REPLAY IN %ds", result.replayIn)
		replayButton.Interactable, replayButton.Selectable = canReplay, canReplay
		if canReplay and UserInputService.PreferredInput == Enum.PreferredInput.Gamepad and not GuiService.SelectedObject then
			GuiService.SelectedObject = replayButton
		end
	end
end

return Panel
