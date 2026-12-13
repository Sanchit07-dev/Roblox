--!strict
--[[
	LocalHUDController.client.luau
	Client-side HUD and Interactive Terminal Menu for SHIFT 13: The Night Audit
	
	Features:
	- Atmospheric horror retro terminal aesthetic
	- Dynamic shift timer and evidence counter
	- Specific anomaly category reporting modal (triggered by ProximityPrompt or UI button)
	- Real-time feedback alerts from server validation
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- Load Config & Remotes
local AnomalyConfig = require(ReplicatedStorage:WaitForChild("AnomalyConfig") :: ModuleScript)
local remotesFolder = ReplicatedStorage:WaitForChild("Shift13Remotes")
local shiftStateUpdateRemote = remotesFolder:WaitForChild("ShiftStateUpdate") :: RemoteEvent
local submitReportRemote = remotesFolder:WaitForChild("SubmitReport") :: RemoteEvent
local requestTerminalRemote = remotesFolder:WaitForChild("RequestTerminalUI") :: RemoteEvent
local requestStateRemote = remotesFolder:WaitForChild("RequestShiftState") :: RemoteEvent

type Snapshot = {
	phase: string,
	roundId: number,
	timeRemaining: number,
	evidence: number,
	filed: number,
	total: number,
	eligible: boolean,
	submitted: boolean,
	answer: string?,
	personal: { outcome: string, evidenceDelta: number }?,
	team: { correct: number, incorrect: number, missed: number, success: boolean, reason: string }?,
}

local snapshot: Snapshot? = nil
local pendingReport = false
local pendingVersion = 0

--------------------------------------------------------------------------------
-- CREATE SCREEN GUI
--------------------------------------------------------------------------------
local screenGui = playerGui:FindFirstChild("Shift13HUD") :: ScreenGui?
if not screenGui then
	screenGui = Instance.new("ScreenGui")
	screenGui.Name = "Shift13HUD"
	screenGui.ResetOnSpawn = false
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.Parent = playerGui
end
screenGui.ResetOnSpawn = false

-- Main Canvas Container
local mainCanvas = Instance.new("Frame")
mainCanvas.Name = "MainCanvas"
mainCanvas.Size = UDim2.new(1, 0, 1, 0)
mainCanvas.BackgroundTransparency = 1
mainCanvas.Parent = screenGui

--------------------------------------------------------------------------------
-- TOP STATUS BAR
--------------------------------------------------------------------------------
local topBar = Instance.new("Frame")
topBar.Name = "TopBar"
topBar.AnchorPoint = Vector2.zero
topBar.Size = UDim2.new(0.86, 0, 0, 113)
topBar.Position = UDim2.fromOffset(12, 8)
topBar.BackgroundColor3 = Color3.fromRGB(13, 22, 23)
topBar.BackgroundTransparency = 0.2
topBar.BorderSizePixel = 0
topBar.Parent = mainCanvas

local topCorner = Instance.new("UICorner")
topCorner.CornerRadius = UDim.new(0, 8)
topCorner.Parent = topBar

local topStroke = Instance.new("UIStroke")
topStroke.Color = Color3.fromRGB(51, 76, 68)
topStroke.Thickness = 1.5
topStroke.Parent = topBar

local topSize = Instance.new("UISizeConstraint")
topSize.MaxSize = Vector2.new(392, 113)
topSize.Parent = topBar

for y = 7, 106, 8 do
	local line = Instance.new("Frame")
	line.Name = "Scanline"
	line.Position = UDim2.fromOffset(6, y)
	line.Size = UDim2.new(1, -12, 0, 1)
	line.BackgroundColor3 = Color3.fromRGB(102, 159, 135)
	line.BackgroundTransparency = 0.94
	line.BorderSizePixel = 0
	line.Parent = topBar
end

local function makeReadout(name: string, y: number, height: number, textSize: number, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.Position = UDim2.fromOffset(12, y)
	label.Size = UDim2.new(1, -24, 0, height)
	label.BackgroundTransparency = 1
	label.TextColor3 = color
	label.Font = Enum.Font.Code
	label.TextSize = textSize
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextWrapped = true
	label.Parent = topBar
	return label
end

local shiftTitleLabel = makeReadout("ShiftTitle", 6, 20, 17, Color3.fromRGB(220, 225, 235))
local timerLabel = makeReadout("TimerLabel", 25, 17, 15, Color3.fromRGB(255, 195, 80))
local evidenceLabel = makeReadout("EvidenceLabel", 43, 17, 15, Color3.fromRGB(80, 220, 140))
local reportsLabel = makeReadout("ReportsLabel", 61, 17, 15, Color3.fromRGB(220, 225, 235))
local statusLabel = makeReadout("StatusLabel", 79, 29, 14, Color3.fromRGB(160, 200, 200))
shiftTitleLabel.Text = "SHIFT 13 // THE NIGHT AUDIT"
timerLabel.Text = "TIME: --:--"
evidenceLabel.Text = "EVIDENCE: --"
reportsLabel.Text = "REPORTS FILED: --"
statusLabel.Text = "CONNECTING TO AUDIT CONTROL..."

local resultPanel = Instance.new("TextLabel")
resultPanel.Name = "AuditResults"
resultPanel.AnchorPoint = Vector2.new(0.5, 0)
resultPanel.Position = UDim2.new(0.5, 0, 0, 129)
resultPanel.Size = UDim2.new(0.94, 0, 0, 104)
resultPanel.BackgroundColor3 = Color3.fromRGB(15, 17, 22)
resultPanel.BackgroundTransparency = 0.1
resultPanel.TextColor3 = Color3.fromRGB(220, 235, 225)
resultPanel.Font = Enum.Font.Code
resultPanel.TextSize = 14
resultPanel.TextWrapped = true
resultPanel.Visible = false
resultPanel.Parent = mainCanvas
local resultSize = Instance.new("UISizeConstraint")
resultSize.MaxSize = Vector2.new(660, 104)
resultSize.Parent = resultPanel
local resultCorner = Instance.new("UICorner")
resultCorner.CornerRadius = UDim.new(0, 6)
resultCorner.Parent = resultPanel

local feedback = Instance.new("TextLabel")
feedback.Name = "TerminalFeedback"
feedback.AnchorPoint = Vector2.new(0.5, 1)
feedback.Position = UDim2.new(0.5, 0, 1, -72)
feedback.Size = UDim2.new(0.88, 0, 0, 42)
feedback.BackgroundColor3 = Color3.fromRGB(38, 28, 22)
feedback.BackgroundTransparency = 0.1
feedback.TextColor3 = Color3.fromRGB(255, 216, 165)
feedback.Font = Enum.Font.Code
feedback.TextSize = 14
feedback.TextWrapped = true
feedback.Visible = false
feedback.ZIndex = 5
feedback.Parent = mainCanvas
local feedbackSize = Instance.new("UISizeConstraint")
feedbackSize.MaxSize = Vector2.new(540, 42)
feedbackSize.Parent = feedback
local feedbackCorner = Instance.new("UICorner")
feedbackCorner.CornerRadius = UDim.new(0, 6)
feedbackCorner.Parent = feedback

local feedbackVersion = 0
local function showFeedback(message: string)
	feedbackVersion += 1
	local version = feedbackVersion
	feedback.Text = message
	feedback.Visible = true
	task.delay(4, function()
		if feedbackVersion == version then
			feedback.Visible = false
		end
	end)
end

--------------------------------------------------------------------------------
-- TERMINAL REPORTING MODAL MENU
--------------------------------------------------------------------------------
local modalOverlay = Instance.new("Frame")
modalOverlay.Name = "TerminalModalOverlay"
modalOverlay.Size = UDim2.new(1, 0, 1, 0)
modalOverlay.BackgroundColor3 = Color3.fromRGB(5, 5, 10)
modalOverlay.BackgroundTransparency = 0.5
modalOverlay.Visible = false
modalOverlay.Active = true
modalOverlay.ZIndex = 4
modalOverlay.Parent = mainCanvas

local terminalWindow = Instance.new("Frame")
terminalWindow.Name = "TerminalWindow"
terminalWindow.AnchorPoint = Vector2.new(0.5, 0.5)
terminalWindow.Size = UDim2.fromScale(0.94, 0.93)
terminalWindow.Position = UDim2.fromScale(0.5, 0.5)
terminalWindow.BackgroundColor3 = Color3.fromRGB(12, 14, 18)
terminalWindow.BorderSizePixel = 0
terminalWindow.Parent = modalOverlay
local windowSize = Instance.new("UISizeConstraint")
windowSize.MaxSize = Vector2.new(560, 520)
windowSize.Parent = terminalWindow

local winCorner = Instance.new("UICorner")
winCorner.CornerRadius = UDim.new(0, 10)
winCorner.Parent = terminalWindow

local winStroke = Instance.new("UIStroke")
winStroke.Color = Color3.fromRGB(0, 255, 150)
winStroke.Thickness = 2
winStroke.Parent = terminalWindow

-- Window Header
local winHeader = Instance.new("TextLabel")
winHeader.Name = "Header"
winHeader.Size = UDim2.new(1, -30, 0, 36)
winHeader.Position = UDim2.new(0, 15, 0, 12)
winHeader.BackgroundTransparency = 1
winHeader.Font = Enum.Font.Code
winHeader.TextSize = 17
winHeader.TextWrapped = true
winHeader.TextColor3 = Color3.fromRGB(0, 255, 160)
winHeader.TextXAlignment = Enum.TextXAlignment.Left
winHeader.Text = "> AUDIT TERMINAL // FILE A REPORT"
winHeader.Parent = terminalWindow

local winSubheader = Instance.new("TextLabel")
winSubheader.Name = "Subheader"
winSubheader.Size = UDim2.new(1, -30, 0, 28)
winSubheader.Position = UDim2.new(0, 15, 0, 48)
winSubheader.BackgroundTransparency = 1
winSubheader.Font = Enum.Font.Gotham
winSubheader.TextSize = 13
winSubheader.TextColor3 = Color3.fromRGB(150, 160, 175)
winSubheader.TextXAlignment = Enum.TextXAlignment.Left
winSubheader.Text = "Choose a category or press 1–7. Q closes this terminal."
winSubheader.TextWrapped = true
winSubheader.Parent = terminalWindow

-- Category Buttons Scroll Frame
local scrollList = Instance.new("ScrollingFrame")
scrollList.Name = "CategoryList"
scrollList.Size = UDim2.new(1, -30, 1, -140)
scrollList.Position = UDim2.new(0, 15, 0, 80)
scrollList.BackgroundTransparency = 1
scrollList.ScrollBarThickness = 6
scrollList.ScrollingDirection = Enum.ScrollingDirection.Y
scrollList.AutomaticCanvasSize = Enum.AutomaticSize.Y
scrollList.CanvasSize = UDim2.fromOffset(0, 0)
scrollList.ScrollBarImageColor3 = Color3.fromRGB(0, 255, 150)
scrollList.Parent = terminalWindow

local listLayout = Instance.new("UIListLayout")
listLayout.Padding = UDim.new(0, 8)
listLayout.SortOrder = Enum.SortOrder.LayoutOrder
listLayout.Parent = scrollList

local categoryButtons: { [string]: TextButton } = {}

local function setCategoryButtonsEnabled(enabled: boolean)
	for _, btn in pairs(categoryButtons) do
		btn.Active = enabled
		btn.Selectable = enabled
		btn.AutoButtonColor = enabled
		btn.BackgroundTransparency = enabled and 0.2 or 0.6
	end
end

local function canReport(state: Snapshot?): boolean
	return state ~= nil and state.phase == "Active" and state.eligible and not state.submitted
end

local function fileReport(categoryId: string)
	local state = snapshot
	if not state or not modalOverlay.Visible or not canReport(state) or pendingReport then
		return
	end

	pendingReport = true
	pendingVersion += 1
	local version = pendingVersion
	setCategoryButtonsEnabled(false)
	submitReportRemote:FireServer(state.roundId, categoryId)

	-- A throttled request has no response; let the player retry after a short wait.
	task.delay(2, function()
		if pendingVersion == version and pendingReport then
			pendingReport = false
			setCategoryButtonsEnabled(canReport(snapshot))
		end
	end)
end

-- Generate buttons dynamically from AnomalyConfig
for i, categoryId in ipairs(AnomalyConfig.CategoryList) do
	local info = AnomalyConfig.Categories[categoryId]
	if not info then continue end

	local btn = Instance.new("TextButton")
	btn.Name = "Btn_" .. categoryId
	btn.Size = UDim2.new(1, -10, 0, 70)
	btn.BackgroundColor3 = (categoryId == "Normal") and Color3.fromRGB(20, 35, 30) or Color3.fromRGB(22, 26, 34)
	btn.BackgroundTransparency = 0.2
	btn.BorderSizePixel = 0
	btn.Text = ""
	btn.LayoutOrder = i
	btn.Parent = scrollList

	local btnCorner = Instance.new("UICorner")
	btnCorner.CornerRadius = UDim.new(0, 6)
	btnCorner.Parent = btn

	local btnStroke = Instance.new("UIStroke")
	btnStroke.Color = (categoryId == "Normal") and Color3.fromRGB(46, 204, 113) or Color3.fromRGB(45, 55, 70)
	btnStroke.Thickness = 1.2
	btnStroke.Parent = btn

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Name = "NameLabel"
	nameLabel.Size = UDim2.new(1, -90, 0, 24)
	nameLabel.Position = UDim2.new(0, 14, 0, 5)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Font = Enum.Font.GothamBold
	nameLabel.TextSize = 14
	nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
	nameLabel.TextColor3 = (categoryId == "Normal") and Color3.fromRGB(80, 240, 140) or Color3.fromRGB(230, 235, 245)
	nameLabel.TextXAlignment = Enum.TextXAlignment.Left
	nameLabel.Text = string.format("%d  %s  %s", i, info.icon, info.displayName)
	nameLabel.Parent = btn

	local hintLabel = Instance.new("TextLabel")
	hintLabel.Name = "HintLabel"
	hintLabel.Size = UDim2.new(1, -26, 0, 36)
	hintLabel.Position = UDim2.new(0, 14, 0, 27)
	hintLabel.BackgroundTransparency = 1
	hintLabel.Font = Enum.Font.Gotham
	hintLabel.TextSize = 12
	hintLabel.TextColor3 = Color3.fromRGB(140, 150, 165)
	hintLabel.TextXAlignment = Enum.TextXAlignment.Left
	hintLabel.TextWrapped = true
	hintLabel.TextYAlignment = Enum.TextYAlignment.Top
	hintLabel.Text = info.hint
	hintLabel.Parent = btn

	local rewardBadge = Instance.new("TextLabel")
	rewardBadge.Name = "RewardBadge"
	rewardBadge.Size = UDim2.new(0, 58, 0, 24)
	rewardBadge.Position = UDim2.new(1, -68, 0, 5)
	rewardBadge.BackgroundColor3 = Color3.fromRGB(15, 20, 28)
	rewardBadge.BackgroundTransparency = 0.3
	rewardBadge.Font = Enum.Font.Code
	rewardBadge.TextSize = 12
	rewardBadge.TextColor3 = Color3.fromRGB(255, 200, 80)
	rewardBadge.Text = string.format("+%d PTS", info.evidenceReward)
	rewardBadge.Parent = btn

	local badgeCorner = Instance.new("UICorner")
	badgeCorner.CornerRadius = UDim.new(0, 4)
	badgeCorner.Parent = rewardBadge

	btn.Activated:Connect(function()
		fileReport(categoryId)
	end)

	categoryButtons[categoryId] = btn
end

-- Close / Cancel Button
local closeBtn = Instance.new("TextButton")
closeBtn.Name = "CloseButton"
closeBtn.Modal = true
closeBtn.Selectable = true
closeBtn.Size = UDim2.new(1, -30, 0, 42)
closeBtn.Position = UDim2.new(0, 15, 1, -54)
closeBtn.BackgroundColor3 = Color3.fromRGB(30, 34, 42)
closeBtn.BorderSizePixel = 0
closeBtn.Font = Enum.Font.GothamBold
closeBtn.TextSize = 14
closeBtn.TextColor3 = Color3.fromRGB(200, 205, 215)
closeBtn.Text = "DISMISS / CANCEL"
closeBtn.Parent = terminalWindow

local closeCorner = Instance.new("UICorner")
closeCorner.CornerRadius = UDim.new(0, 6)
closeCorner.Parent = closeBtn

modalOverlay:GetPropertyChangedSignal("Visible"):Connect(function()
	screenGui:SetAttribute("AuditMenuOpen", modalOverlay.Visible)
	if modalOverlay.Visible and UserInputService:GetLastInputType().Name:find("Gamepad", 1, true) then
		GuiService.SelectedObject = categoryButtons.Normal or closeBtn
	elseif not modalOverlay.Visible and GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(modalOverlay) then
		GuiService.SelectedObject = nil
	end
end)

closeBtn.Activated:Connect(function()
	modalOverlay.Visible = false
end)

--------------------------------------------------------------------------------
-- BOTTOM QUICK-ACCESS AUDIT BUTTON (For HUD convenience)
--------------------------------------------------------------------------------
local quickAuditBtn = Instance.new("TextButton")
quickAuditBtn.Name = "QuickAuditBtn"
quickAuditBtn.Size = UDim2.new(0, 190, 0, 44)
quickAuditBtn.AnchorPoint = Vector2.new(0.5, 1)
quickAuditBtn.Position = UDim2.new(0.5, 0, 1, -14)
quickAuditBtn.BackgroundColor3 = Color3.fromRGB(15, 28, 22)
quickAuditBtn.BorderSizePixel = 0
quickAuditBtn.Font = Enum.Font.Code
quickAuditBtn.TextSize = 14
quickAuditBtn.TextColor3 = Color3.fromRGB(0, 255, 150)
quickAuditBtn.Text = "AUDIT TERMINAL [T]"
quickAuditBtn.Parent = mainCanvas

local qCorner = Instance.new("UICorner")
qCorner.CornerRadius = UDim.new(0, 6)
qCorner.Parent = quickAuditBtn

local qStroke = Instance.new("UIStroke")
qStroke.Color = Color3.fromRGB(0, 200, 120)
qStroke.Thickness = 1.2
qStroke.Parent = quickAuditBtn

quickAuditBtn.Activated:Connect(function()
	requestTerminalRemote:FireServer()
end)

local PHASE_LABELS: { [string]: string } = {
	WaitingForPlayers = "WAITING FOR PLAYERS",
	Preparation = "PREPARATION",
	Active = "ACTIVE",
	Results = "RESULTS",
	Intermission = "INTERMISSION",
}
local AUDIT_KEYS = {
	Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four,
	Enum.KeyCode.Five, Enum.KeyCode.Six, Enum.KeyCode.Seven,
}

shiftStateUpdateRemote.OnClientEvent:Connect(function(state: Snapshot, notice: string?, openAudit: boolean?)
	local previous = snapshot
	snapshot = state
	screenGui:SetAttribute("AuditRoundId", state.roundId)
	screenGui:SetAttribute("AuditPhase", state.phase)
	local movedPhase = not previous or previous.phase ~= state.phase or previous.roundId ~= state.roundId
	if movedPhase then
		feedbackVersion += 1
		feedback.Visible = false
	end
	if movedPhase or notice or state.submitted then
		pendingReport = false
		pendingVersion += 1
	end
	if not canReport(state) then
		modalOverlay.Visible = false
	elseif openAudit then
		screenGui:SetAttribute("SettingsOpen", false)
		scrollList.CanvasPosition = Vector2.zero
		modalOverlay.Visible = true
	end
	setCategoryButtonsEnabled(canReport(state) and not pendingReport)

	local title = if state.roundId == 0 then "SHIFT 13 // THE NIGHT AUDIT"
		else string.format("SHIFT 13 // AUDIT #%02d", state.roundId)
	shiftTitleLabel.Text = title
	local timeLabel = PHASE_LABELS[state.phase] or state.phase
	timerLabel.Text = if state.phase == "WaitingForPlayers" then timeLabel
		else string.format("%s  %02d:%02d", timeLabel, math.floor(state.timeRemaining / 60), state.timeRemaining % 60)
	evidenceLabel.Text = string.format("EVIDENCE: %d", state.evidence)
	reportsLabel.Text = string.format("REPORTS FILED: %d/%d", state.filed, state.total)

	if state.phase == "Preparation" then
		statusLabel.Text = "STATUS: CALIBRATING OFFICE BASELINE"
	elseif state.phase == "Active" then
		if state.submitted then
			statusLabel.Text = "STATUS: REPORT SUBMITTED — AWAITING RESULTS"
		elseif not state.eligible then
			statusLabel.Text = "STATUS: WAITING FOR THE NEXT SHIFT"
		else
			statusLabel.Text = "STATUS: INVESTIGATE AND FILE AT THE TERMINAL"
		end
	elseif state.phase == "Results" or state.phase == "Intermission" then
		statusLabel.Text = "STATUS: AUDIT CLOSED"
	else
		statusLabel.Text = "STATUS: STANDBY"
	end

	local team, personal = state.team, state.personal
	if team and state.answer then
		local answer = AnomalyConfig.Categories[state.answer]
		local auditResult = if team.success then "TEAM PASSED" else "TEAM DID NOT PASS"
		local ending = if team.reason == "TimeExpired" then "TIME EXPIRED" else "REPORTING COMPLETE"
		local yourResult = if personal
			then string.format("YOUR REPORT: %s  |  EVIDENCE %+.0f", string.upper(personal.outcome), personal.evidenceDelta)
			else "YOUR REPORT: NOT ELIGIBLE THIS AUDIT"
		resultPanel.Text = string.format("%s  ·  %s\nCONDITION: %s\nCORRECT %d  /  INCORRECT %d  /  MISSED %d\n%s",
			auditResult, ending, answer.displayName, team.correct, team.incorrect, team.missed, yourResult)
		resultPanel.Visible = true
	else
		resultPanel.Visible = false
	end
	if notice then
		showFeedback(notice)
	end
end)

UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	if input.KeyCode == Enum.KeyCode.Escape and modalOverlay.Visible then
		modalOverlay.Visible = false
		return
	end
	if gameProcessed or screenGui:GetAttribute("SettingsOpen") or UserInputService:GetFocusedTextBox() then
		return
	end
	if modalOverlay.Visible then
		if input.KeyCode == Enum.KeyCode.Q then
			modalOverlay.Visible = false
		else
			local categoryIndex = table.find(AUDIT_KEYS, input.KeyCode)
			if categoryIndex then
				fileReport(AnomalyConfig.CategoryList[categoryIndex])
			end
		end
	elseif input.KeyCode == Enum.KeyCode.T then
		requestTerminalRemote:FireServer()
	end
end)

requestStateRemote:FireServer()
