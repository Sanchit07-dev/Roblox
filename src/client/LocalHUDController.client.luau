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
local BuildingConfig = require(ReplicatedStorage:WaitForChild("BuildingConfig") :: ModuleScript)
local Catalog = require(ReplicatedStorage:WaitForChild("AnomalyCatalog") :: ModuleScript)
local SessionConfig = require(ReplicatedStorage:WaitForChild("SessionConfig") :: ModuleScript)
local AnomalyConfig = require(ReplicatedStorage:WaitForChild("AnomalyConfig") :: ModuleScript)
local remotesFolder = ReplicatedStorage:WaitForChild("Shift13Remotes")
local shiftStateUpdateRemote = remotesFolder:WaitForChild("ShiftStateUpdate") :: RemoteEvent
local submitReportRemote = remotesFolder:WaitForChild("SubmitReport") :: RemoteEvent
local requestTerminalRemote = remotesFolder:WaitForChild("RequestTerminalUI") :: RemoteEvent
local requestStateRemote = remotesFolder:WaitForChild("RequestShiftState") :: RemoteEvent
local replayRemote = remotesFolder:WaitForChild("ReplaySession") :: RemoteEvent
local ResultsPanel = require(script.Parent:WaitForChild("SessionResults") :: ModuleScript)

type Snapshot = {
	phase: string,
	sessionId: number,
	shift: number,
	stage: string,
	threat: number,
	level: number,
	reality: boolean,
	warning: string,
	objective: string,
	sessionResult: any?,
	orienting: boolean,
	answerTitle: string?,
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
local showDebrief = ResultsPanel.mount(screenGui, function(id)
	replayRemote:FireServer(id)
end)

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
topBar.Size = UDim2.new(0.86, 0, 0, 138)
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
topSize.MaxSize = Vector2.new(392, 138)
topSize.Parent = topBar

for y = 7, 130, 8 do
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
local threatLabel = makeReadout("ThreatLabel", 78, 16, 14, Color3.fromRGB(223, 173, 109))
local threatTrack = Instance.new("Frame")
threatTrack.Name = "ThreatTrack"
threatTrack.Position = UDim2.fromOffset(12, 96)
threatTrack.Size = UDim2.new(1, -24, 0, 2)
threatTrack.BackgroundColor3 = Color3.fromRGB(55, 63, 61)
threatTrack.BorderSizePixel = 0
threatTrack.Parent = topBar
local threatFill = Instance.new("Frame")
threatFill.Name = "ThreatFill"
threatFill.Size = UDim2.fromScale(0, 1)
threatFill.BackgroundColor3 = threatLabel.TextColor3
threatFill.BorderSizePixel = 0
threatFill.Parent = threatTrack
local statusLabel = makeReadout("StatusLabel", 101, 34, 13, Color3.fromRGB(160, 200, 200))
shiftTitleLabel.Text = "SHIFT 13 // THE NIGHT AUDIT"
timerLabel.Text = "TIME: --:--"
evidenceLabel.Text = "EVIDENCE: --"
reportsLabel.Text = "REPORTS FILED: --"
statusLabel.Text = "CONNECTING TO AUDIT CONTROL..."

local roomTag = makeReadout("RoomIndicator", 137, 24, 13, Color3.fromRGB(160, 227, 195))
roomTag.BackgroundColor3 = Color3.fromRGB(13, 24, 24)
roomTag.BackgroundTransparency = 0.16
roomTag.TextXAlignment = Enum.TextXAlignment.Center
roomTag.Size = UDim2.new(1, -24, 0, 21)
local roomCorner = Instance.new("UICorner")
roomCorner.CornerRadius = UDim.new(0, 4)
roomCorner.Parent = roomTag
task.spawn(function()
	local currentText = ""
	while screenGui.Parent do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local room = if root and root:IsA("BasePart") then BuildingConfig.roomAt(root.Position.X, root.Position.Z) else nil
		local nextText = if room then room.number.." / "..room.short else ""
		if nextText ~= currentText then roomTag.Text = nextText; currentText = nextText end
		roomTag.Visible = room ~= nil
		task.wait(.23)
	end
end)

local resultPanel = Instance.new("TextLabel")
resultPanel.Name = "AuditResults"
resultPanel.AnchorPoint = Vector2.new(0.5, 0)
resultPanel.Position = UDim2.new(0.5, 0, 0, 166)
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
winSubheader.Text = ""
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

local closeBtn = Instance.new("TextButton")
closeBtn.Name = "CloseButton"
closeBtn.Modal = true
closeBtn.Selectable = true
closeBtn.Size = UDim2.new(1, -30, 0, 44)
closeBtn.Position = UDim2.new(0, 15, 1, -54)
closeBtn.BackgroundColor3 = Color3.fromRGB(30, 34, 42)
closeBtn.BorderSizePixel = 0
closeBtn.Font = Enum.Font.Code
closeBtn.TextSize = 15
closeBtn.TextColor3 = Color3.fromRGB(200, 205, 215)
closeBtn.Parent = terminalWindow
local closeCorner = Instance.new("UICorner")
closeCorner.CornerRadius = UDim.new(0, 6)
closeCorner.Parent = closeBtn

type Step = "Kind" | "Room" | "Category" | "Confirm"
type Choice = { button: TextButton, select: () -> () }
local step: Step = "Kind"
local selectedRoom: string? = nil
local selectedCategory: string? = nil
local choices: {Choice} = {}

local function setCategoryButtonsEnabled(enabled: boolean)
	for _, choice in ipairs(choices) do
		local button = choice.button
		button.Interactable = enabled
		button.Selectable = enabled
		button.AutoButtonColor = enabled
		button.BackgroundTransparency = if enabled then 0.1 else 0.55
	end
	closeBtn.Interactable = not pendingReport
end

local function canReport(state: Snapshot?): boolean
	return state ~= nil and state.phase == "Active" and state.eligible and not state.submitted and player:GetAttribute("AuditStatus") == "Alive"
end

local function fileReport()
	local state, category = snapshot, selectedCategory
	if not state or not category or step ~= "Confirm" or not modalOverlay.Visible or not canReport(state) or pendingReport then return end
	pendingReport = true
	pendingVersion += 1
	local version = pendingVersion
	setCategoryButtonsEnabled(false)
	submitReportRemote:FireServer(state.roundId, category, selectedRoom, state.sessionId)
	task.delay(2, function()
		if pendingVersion == version and pendingReport then
			pendingReport = false
			setCategoryButtonsEnabled(canReport(snapshot))
		end
	end)
end

local function focusFirst()
	if modalOverlay.Visible and UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = if choices[1] then choices[1].button else closeBtn
	end
end

local function addChoice(id: string, title: string, detail: string, activate: () -> ())
	local i = #choices+1
	local btn = Instance.new("TextButton")
	btn.Name = "Btn_" .. id
	btn.Size = UDim2.new(1, -9, 0, if detail == "" then 48 else 66)
	btn.BackgroundColor3 = if id=="Confirm" then Color3.fromRGB(24,66,49) else Color3.fromRGB(22, 34, 35)
	btn.BorderSizePixel = 0
	btn.Text = ""
	btn.LayoutOrder = i
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0,6)
	corner.Parent = btn
	local name = Instance.new("TextLabel")
	name.Font = Enum.Font.Code
	name.TextColor3 = Color3.fromRGB(178,228,201)
	name.BackgroundTransparency = 1
	name.Text = ("%d  %s"):format(i,title)
	name.TextSize = 16
	name.TextWrapped = true
	name.TextXAlignment = Enum.TextXAlignment.Left
	name.Position = UDim2.fromOffset(12,3)
	name.Size = UDim2.new(1,-24,0,if detail == "" then 42 else 29)
	name.Parent = btn
	if detail ~= "" then
		local desc = Instance.new("TextLabel")
		desc.Font = Enum.Font.Gotham
		desc.Text = detail
		desc.TextSize = 12
		desc.TextWrapped = true
		desc.TextXAlignment = Enum.TextXAlignment.Left
		desc.TextColor3 = Color3.fromRGB(162,181,184)
		desc.BackgroundTransparency = 1
		desc.Position = UDim2.fromOffset(12,32)
		desc.Size = UDim2.new(1,-24,0,30)
		desc.Parent = btn
	end
	local function selectChoice()
		if modalOverlay.Visible and not pendingReport and canReport(snapshot) then activate() end
	end
	btn.Activated:Connect(selectChoice)
	btn.Parent = scrollList
	table.insert(choices,{button=btn,select=selectChoice})
end

local function renderChoices()
	for _, choice in ipairs(choices) do choice.button:Destroy() end
	table.clear(choices)
	scrollList.CanvasPosition = Vector2.zero
	closeBtn.Text = if step == "Kind" then "CLOSE / Q" else "BACK / Q"
	local state = snapshot
	if not state then return end
	if step == "Kind" then
		winSubheader.Text = "01  /  Choose a report type"
		addChoice("Normal","Normal","The building matches its baseline.",function()
			selectedRoom,selectedCategory,step = nil,"Normal","Confirm"
			renderChoices()
		end)
		addChoice("Anomaly","Report anomaly","Identify its room and category.",function()
			selectedRoom,selectedCategory,step = nil,nil,"Room"
			renderChoices()
		end)
	elseif step == "Room" then
		winSubheader.Text = "02  /  Where did you see it?"
		for _, room in ipairs(BuildingConfig.Zones) do
			if BuildingConfig.isAccessible(room.id,state.shift) then
				addChoice(room.id,room.number.." / "..room.label,"",function()
					selectedRoom,step = room.id,"Category"; renderChoices()
				end)
			end
		end
	elseif step == "Category" and selectedRoom then
		winSubheader.Text = "03  /  "..BuildingConfig.ById[selectedRoom].label
		local options = Catalog.categories(selectedRoom)
		for _, id in ipairs(AnomalyConfig.CategoryList) do
			if options[id] then
				local category = AnomalyConfig.Categories[id]
				addChoice(id,category.displayName,category.hint,function()
					selectedCategory,step = id,"Confirm"; renderChoices()
				end)
			end
		end
	elseif step == "Confirm" and selectedCategory then
		winSubheader.Text = "04  /  Review your report before filing"
		local category = AnomalyConfig.Categories[selectedCategory]
		local roomName = if selectedRoom then BuildingConfig.ById[selectedRoom].label.."  /  " else ""
		addChoice("Confirm","File report",roomName..category.displayName,fileReport)
	end
	setCategoryButtonsEnabled(canReport(state) and not pendingReport)
	focusFirst()
end

local function goBack()
	if pendingReport then return end
	if step == "Kind" then modalOverlay.Visible = false; return end
	if step == "Room" or (step == "Confirm" and not selectedRoom) then step = "Kind"
	elseif step == "Category" then step = "Room"
	else step = "Category" end
	renderChoices()
end

modalOverlay:GetPropertyChangedSignal("Visible"):Connect(function()
	screenGui:SetAttribute("AuditMenuOpen", modalOverlay.Visible)
	if modalOverlay.Visible then
		focusFirst()
	elseif GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(modalOverlay) then
		GuiService.SelectedObject = nil
	end
end)
closeBtn.Activated:Connect(goBack)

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
	Encounter = "ENCOUNTER",
	FinalOverride = "LOCKDOWN",
	FinalEscape = "EVACUATE",
	Victory = "VICTORY",
	Defeat = "DEFEAT",
}
local AUDIT_KEYS = {
	Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four,
	Enum.KeyCode.Five, Enum.KeyCode.Six, Enum.KeyCode.Seven,
}

local function healthPercent(): number
	local health = player:GetAttribute("AuditHealth")
	if typeof(health) ~= "number" then return 0 end
	return math.round(100 * health / SessionConfig.Survival.Health)
end

shiftStateUpdateRemote.OnClientEvent:Connect(function(state: Snapshot, notice: string?, openAudit: boolean?)
	local previous = snapshot
	snapshot = state
	screenGui:SetAttribute("AuditRoundId", state.roundId)
	screenGui:SetAttribute("AuditPhase", state.phase)
	screenGui:SetAttribute("RealityDesync", state.reality)
	local level = SessionConfig.Threat.Levels[state.level].name
	showDebrief(state.stage, state.sessionId, state.threat, level, state.sessionResult)
	local movedPhase = not previous or previous.phase ~= state.phase or previous.roundId ~= state.roundId or previous.sessionId ~= state.sessionId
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
		if not modalOverlay.Visible then
			step, selectedRoom, selectedCategory = "Kind", nil, nil
			renderChoices()
			modalOverlay.Visible = true
		end
	end
	setCategoryButtonsEnabled(canReport(state) and not pendingReport)

	shiftTitleLabel.Text = if state.shift == 0 then "SHIFT 13 // THE NIGHT AUDIT"
		else string.format("SHIFT 13 // AUDIT %02d / %02d", state.shift, SessionConfig.FinalShift)
	local timeLabel = if state.orienting then "ORIENTATION" else PHASE_LABELS[state.phase] or state.phase
	timerLabel.Text = if state.phase == "WaitingForPlayers" then timeLabel
		else string.format("%s  %02d:%02d", timeLabel, math.floor(state.timeRemaining / 60), state.timeRemaining % 60)
	evidenceLabel.Text = string.format("EVIDENCE: %d", state.evidence)
	local health = healthPercent()
	reportsLabel.Text = if state.stage == "Audits" then string.format("HEALTH %d%%  /  FILED %d/%d", health, state.filed, state.total)
		else string.format("HEALTH %d%%", health)
	threatLabel.Text = string.format("THREAT %d%%  /  %s", state.threat, string.upper(level))
	threatFill.Size = UDim2.fromScale(state.threat / 100, 1)
	threatFill.BackgroundColor3 = if state.level >= 4 then Color3.fromRGB(234, 126, 105) else threatLabel.TextColor3
	quickAuditBtn.Visible = state.phase == "Active" and player:GetAttribute("AuditStatus") == "Alive"

	if state.stage ~= "Audits" then
		statusLabel.Text = if state.warning == "" then state.objective else state.warning .. "\n" .. state.objective
	elseif state.phase == "Preparation" then
		statusLabel.Text = if state.orienting then "BASELINE TOUR  /  LEARN THE ROOMS" else "PREPARATION  /  CHECK THE BASELINE"
	elseif state.phase == "Active" then
		if state.submitted then
			statusLabel.Text = "STATUS: REPORT SUBMITTED — AWAITING RESULTS"
		elseif not state.eligible then
			statusLabel.Text = "STATUS: WAITING FOR THE NEXT SHIFT"
		else
			statusLabel.Text = "INVESTIGATE  /  FILE IN RECEPTION"
		end
	elseif state.phase == "Results" or state.phase == "Intermission" then
		statusLabel.Text = "STATUS: AUDIT CLOSED"
	else
		statusLabel.Text = "STATUS: STANDBY"
	end

	local team, personal = state.team, state.personal
	if team and state.answer then
		local room, categoryId = Catalog.decode(state.answer)
		local category = AnomalyConfig.Categories[categoryId]
		local answer = if room then BuildingConfig.ById[room].label.." / "..category.displayName else category.displayName
		if state.answerTitle then answer ..= "\n"..state.answerTitle end
		local auditResult = if team.success then "TEAM PASSED" else "TEAM DID NOT PASS"
		local ending = if team.reason == "TimeExpired" then "TIME EXPIRED" else "REPORTING COMPLETE"
		local yourResult = if personal
			then string.format("YOUR REPORT: %s  |  EVIDENCE %+.0f", string.upper(personal.outcome), personal.evidenceDelta)
			else "YOUR REPORT: NOT ELIGIBLE THIS AUDIT"
		resultPanel.Text = string.format("%s  ·  %s\nCONDITION: %s\nCORRECT %d  /  INCORRECT %d  /  MISSED %d\n%s",
			auditResult, ending, answer, team.correct, team.incorrect, team.missed, yourResult)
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
		if input.KeyCode == Enum.KeyCode.Q or input.KeyCode == Enum.KeyCode.ButtonB then
			goBack()
		else
			local index = table.find(AUDIT_KEYS, input.KeyCode)
			local choice = index and choices[index]
			if choice then choice.select() end
		end
	elseif input.KeyCode == Enum.KeyCode.T then
		requestTerminalRemote:FireServer()
	end
end)

player:GetAttributeChangedSignal("AuditHealth"):Connect(function()
	local state = snapshot
	if state then
		local health = healthPercent()
		reportsLabel.Text = if state.stage == "Audits" then string.format("HEALTH %d%%  /  FILED %d/%d", health, state.filed, state.total)
			else string.format("HEALTH %d%%", health)
	end
end)
player:GetAttributeChangedSignal("AuditStatus"):Connect(function()
	local state = snapshot
	if state then quickAuditBtn.Visible = state.phase == "Active" and player:GetAttribute("AuditStatus") == "Alive" end
	if player:GetAttribute("AuditStatus") ~= "Alive" then modalOverlay.Visible = false end
end)
requestStateRemote:FireServer()
