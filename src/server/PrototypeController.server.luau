--!strict
-- Single server clock for audits, encounters, survival, and the finale.
local Players = game:GetService("Players")
local R = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local AnomalyConfig = require(R:WaitForChild("AnomalyConfig") :: ModuleScript)
local BuildingConfig = require(R:WaitForChild("BuildingConfig") :: ModuleScript)
local Config = require(R:WaitForChild("SessionConfig") :: ModuleScript)
local AtmosphereConfig = require(R:WaitForChild("AtmosphereConfig") :: ModuleScript)
local Catalog = require(R:WaitForChild("AnomalyCatalog") :: ModuleScript)
local Round = require(script.Parent.RoundManager)
local Session = require(script.Parent.SessionManager)

local settings = AnomalyConfig.Settings
local rewards = { Normal = AnomalyConfig.Categories.Normal.evidenceReward } :: { [string]: number }
for _, definition in ipairs(Catalog.Behaviors) do
	rewards[Catalog.key(definition.room, definition.category)] = AnomalyConfig.Categories[definition.category].evidenceReward
end
local round = Round.new({
	OrientationDuration = Config.Orientation, PreparationDuration = Config.Preparation,
	ShiftDuration = settings.ShiftDuration,
	ResultsDuration = Config.Results, IntermissionDuration = Config.Intermission,
	IncorrectPenalty = settings.IncorrectPenalty,
}, rewards, Config.auditSeconds)
local chosen: { id: string, room: string, category: string, title: string }? = nil
local session: Session.State? = nil
local sessionId = 0
local rng = Random.new()
local connected: { [number]: Player } = {}
local slots: { [number]: number } = {}
local spawnConnections: { [number]: RBXScriptConnection } = {}
local lastCharacters: { [number]: Model } = {}
local spawnOffsets = {
	Vector3.new(-3, 0, -3), Vector3.new(3, 0, -3), Vector3.new(-3, 0, 1), Vector3.new(3, 0, 1),
}

local remotesFolder = Instance.new("Folder")
remotesFolder.Name, remotesFolder.Parent = "Shift13Remotes", R
local function remote(name: string): RemoteEvent
	local event = Instance.new("RemoteEvent")
	event.Name, event.Parent = name, remotesFolder
	return event
end
local stateUpdate, submitReport = remote("ShiftStateUpdate"), remote("SubmitReport")
local requestTerminal, requestSnapshot, replay = remote("RequestTerminalUI"), remote("RequestShiftState"), remote("ReplaySession")
local flashlights = require(script.Parent.FlashlightService).start(remotesFolder)
local updateAtmosphere = require(script.Parent.AtmosphereDirector).start(remotesFolder, AtmosphereConfig.Director)

local office = require(script.Parent.OfficeManager)
local building = require(script.Parent.BuildingManager).ensure()
local anomalies = require(script.Parent.AnomalyManager).start(building.props)
local layout = require(script.Parent.EncounterLayout).build(building)
local terminal = building.prompt :: ProximityPrompt
local spawn = building.spawn :: SpawnLocation
local terminalScreen = terminal.Parent :: BasePart
local terminalText = terminalScreen.TerminalDisplay:FindFirstChildOfClass("TextLabel") :: TextLabel
terminal.MaxActivationDistance, terminal.Enabled = settings.MaxReportDistance, false

local survival = require(script.Parent.SurvivalService).start(Config.Survival, function(id: number) Round.disconnect(round, id) end)

local function sendState(player: Player, now: number, notice: string?, openAudit: boolean?)
	local current = session
	local snapshot: any = Round.snapshot(round, player.UserId, now)
	snapshot.sessionId = if current then current.id else 0
	snapshot.shift = round.shift
	snapshot.stage = if current then current.stage else "Audits"
	snapshot.threat = if current then math.floor(current.threat + 0.5) else 0
	snapshot.level = Config.threatLevel(if current then current.threat else 0)
	snapshot.reality = false
	snapshot.warning = ""
	snapshot.objective = "Inspect the building. File in Reception."
	snapshot.answerTitle = if snapshot.answer and chosen then chosen.title else nil

	if current and current.stage ~= "Audits" then
		local stage = current.stage
		snapshot.phase = stage
		snapshot.eligible, snapshot.submitted = false, false
		snapshot.answer, snapshot.answerTitle, snapshot.team, snapshot.personal = nil, nil, nil, nil
		snapshot.timeRemaining = math.max(0, math.ceil(current.deadline - now))
		if stage == "Encounter" then
			snapshot.reality = snapshot.level >= 3
			snapshot.warning = if current.dangerous then "AUDITOR PRESENT" else "SIGNAL ECHO"
			snapshot.objective = if current.dangerous then "Break sight. Hide or reach Reception." else "Stay alert. Wait for the signal to clear."
		elseif stage == "FinalOverride" or stage == "FinalEscape" then
			snapshot.shift = Config.FinalShift
			snapshot.reality = true
			snapshot.warning = if stage == "FinalOverride" then "SYSTEM FAILURE" else "THE AUDITOR HAS AWAKENED"
			snapshot.objective = if stage == "FinalOverride" then "Room 13 / Enable the emergency override."
				else "Reception / Use the emergency exit."
		else
			snapshot.shift = if current.finalReached then Config.FinalShift else round.shift
			snapshot.objective = if stage == "Victory" then "Evacuation complete." else "The building sealed."
			snapshot.sessionResult = {
				shift = snapshot.shift, totals = current.totals, players = survival.outcomes(),
				escaped = current.escaped[player.UserId] == true, duration = math.max(0, math.floor((current.finishedAt or now) - current.startedAt)),
				replayIn = math.max(0, math.ceil((current.finishedAt or now) + Config.ReplayDelay - now)),
			}
		end
	end
	stateUpdate:FireClient(player, snapshot, notice, openAudit)
end

local hiding = require(script.Parent.HidingService).start(layout.stations, survival, {
	Hiding = Config.Hiding, Room13Shift = BuildingConfig.Access.Room13Shift,
}, function(player, message) sendState(player, Workspace:GetServerTimeNow(), message) end)
local director = require(script.Parent.EncounterDirector).start(building.root, survival, hiding, Config.Encounter)
local lastBroadcast = ""
local requestTimes: { [string]: { [number]: number } } = { report = {}, terminal = {}, snapshot = {}, replay = {}, objective = {} }

local function allow(player: Player, bucket: string, interval: number, now: number): boolean
	if player.Parent ~= Players or connected[player.UserId] ~= player then return false end
	local cache = requestTimes[bucket]
	local last = cache[player.UserId]
	if last and now - last < interval then return false end
	cache[player.UserId] = now
	return true
end

local function chooseAnswer(): string
	chosen = if rng:NextNumber() < settings.AnomalyProbability
		then Catalog.pick(round.shift, rng:NextNumber(), BuildingConfig.isAccessible) else nil
	local definition = chosen
	return if definition then Catalog.key(definition.room, definition.category) else "Normal"
end

local function restoreWorld(now: number)
	director.stop()
	hiding.setEnabled(false, 0, now)
	hiding.reset(now)
	anomalies.reset()
	office.SetBaseline()
	building.doors.setFinal(false)
	building.doors.setShift(0)
	layout.override.Enabled = false
	layout.setExit(false)
	layout.setEmergency(false)
	terminal.Enabled = false
end

local function startSession(now: number)
	restoreWorld(now)
	Round.reset(round)
	survival.reset()
	flashlights.reset()
	sessionId += 1
	session = Session.new(sessionId, now, Config.Threat.Initial)
	chosen = nil
	for _, cache in pairs(requestTimes) do table.clear(cache) end
	for id, player in pairs(connected) do
		survival.join(player, true)
		Round.connect(round, id)
	end
	lastBroadcast = ""
end

local function finish(current: Session.State, now: number)
	if not Session.finish(current, now) then return end
	director.stop()
	hiding.setEnabled(false, round.shift, now)
	layout.override.Enabled = false
	layout.exit.Enabled = false
	layout.setEmergency(false)
	terminal.Enabled = false
end

local function nextWindow(current: Session.State, now: number)
	if round.shift >= Config.FinalShift - 1 then
		Session.beginFinal(current, now, Config.FinalSeconds)
		building.doors.setFinal(true)
		layout.override.Enabled = true
		layout.setEmergency(true)
		terminalText.Text = "SYSTEM FAILURE\nSHIFT 13 / 03 / 13\nROOM 13 OVERRIDE REQUIRED"
		terminalText.TextColor3 = Color3.fromRGB(255, 157, 129)
		hiding.setEnabled(true, Config.FinalShift, now)
		return
	end
	local level = Config.threatLevel(current.threat)
	local encounters = Config.Encounter
	if not Session.canSchedule(current, now, encounters.Cooldown, encounters.MaximumWindows) or rng:NextNumber() >= Config.Threat.Levels[level].chance then return end
	local dangerous = level >= 4 and round.shift >= encounters.FirstDangerousShift
	local seconds = if not dangerous then encounters.SightingSeconds elseif level == 5 then encounters.CriticalSeconds else encounters.HostileSeconds
	Session.beginEncounter(current, now, seconds, dangerous)
	hiding.setEnabled(dangerous, round.shift, now)
	layout.setEmergency(level >= 3)
	if level >= 3 then terminalText.Text = "SIGNAL DESYNCHRONIZED\nSHIFT " .. string.format("%02d / %02d", round.shift, round.shift + 1) end
	director.begin(if dangerous then "Pursuit" else "Sighting", level)
end

local function update(now: number, force: boolean?)
	local current = session
	if not current then return end
	hiding.step(now)
	local stage = current.stage

	if not current.finishedAt and #survival.alives() == 0 then
		finish(current, now)
	elseif stage == "Audits" then
		if round.phase == "Intermission" and now >= round.deadline and round.shift >= Config.FinalShift - 1 then
			nextWindow(current, now)
		elseif Round.advance(round, now, chooseAnswer) then
			building.doors.setShift(round.shift)
			terminal.Enabled = round.phase == "Active"
			anomalies.apply(if round.phase == "Active" and chosen then chosen.id else nil)
			if round.phase == "Results" and round.team then
				local earned = 0
				for _, result in pairs(round.results) do earned += math.max(0, result.evidenceDelta) end
				if Session.settle(current, round.id, round.answer, round.team, earned, Config.Threat) then
					survival.recover(if Config.threatLevel(current.threat) == 5 then Config.Survival.CriticalRecovery else Config.Survival.Recovery)
				end
			elseif round.phase == "Intermission" and round.shift < Config.FinalShift - 1 then
				nextWindow(current, now)
			end
		end
	elseif stage == "Encounter" then
		if now >= current.deadline then
			director.stop()
			hiding.setEnabled(false, round.shift, now)
			layout.setEmergency(false)
			if chosen then chosen = nil end
			anomalies.reset()
			-- Encounter messaging is outside the anomaly manager's active restore.
			office.SetBaseline()
			Session.endEncounter(current)
			round.deadline = now + Config.Intermission
		else
			director.step(now, current.deadline)
		end
	elseif stage == "FinalOverride" or stage == "FinalEscape" then
		if now >= current.deadline then
			finish(current, now)
		elseif stage == "FinalEscape" then
			director.step(now, current.deadline)
		end
	end

	local phase = if current.stage == "Audits" then round.phase else current.stage
	local level = Config.threatLevel(current.threat)
	flashlights.step(now, phase, round.id)
	updateAtmosphere(now, phase, round.id, round.shift, level)
	local displayDeadline = if current.stage == "Audits" then round.deadline else current.deadline
	if current.finishedAt then displayDeadline = current.finishedAt + Config.ReplayDelay end
	local key = string.format("%d/%d/%s/%d", current.id, round.id, phase, math.max(0, math.ceil(displayDeadline - now)))
	if force or key ~= lastBroadcast then
		lastBroadcast = key
		for _, player in pairs(connected) do sendState(player, now) end
	end
end

local function terminalError(player: Player): string?
	local root = survival.body(player)
	if not root then return "You cannot file a report in your current state." end
	local zone = BuildingConfig.roomAt(root.Position.X, root.Position.Z)
	if not zone or zone.id ~= "Reception" or (root.Position - terminalScreen.Position).Magnitude > settings.MaxReportDistance then
		return "Return to the audit terminal in Reception to file your report."
	end
	return nil
end

submitReport.OnServerEvent:Connect(function(player: Player, id: unknown, category: unknown, room: unknown, submittedSession: unknown)
	local now = Workspace:GetServerTimeNow()
	if not allow(player, "report", settings.ReportRequestInterval, now) then return end
	update(now)
	local current = session
	if not current or current.stage ~= "Audits" or submittedSession ~= current.id or not survival.alive(player) then
		sendState(player, now, "This audit is unavailable."); return
	end
	local key, invalid = Catalog.reportKey(room, category, round.shift, BuildingConfig.isAccessible)
	local message = invalid or Round.fileReport(round, player.UserId, id, key, now, terminalError(player))
	if message then sendState(player, now, message) else update(now, true) end
end)

local function useTerminal(player: Player)
	local now = Workspace:GetServerTimeNow()
	if not allow(player, "terminal", settings.TerminalRequestInterval, now) then return end
	update(now)
	local current = session
	local snapshot = Round.snapshot(round, player.UserId, now)
	local message
	if not current or current.stage ~= "Audits" or round.phase ~= "Active" then
		message = "The terminal opens during the active audit."
	elseif snapshot.submitted then
		message = "Report submitted. Awaiting audit results."
	elseif not snapshot.eligible then
		message = "You can file a report in the next audit."
	else
		message = terminalError(player)
	end
	sendState(player, now, message, message == nil)
end
requestTerminal.OnServerEvent:Connect(useTerminal)
terminal.Triggered:Connect(useTerminal)
requestSnapshot.OnServerEvent:Connect(function(player: Player)
	local now = Workspace:GetServerTimeNow()
	if allow(player, "snapshot", settings.SnapshotRequestInterval, now) then
		update(now)
		sendState(player, now)
	end
end)

local function reach(player: Player, anchor: BasePart): BasePart?
	local root, character = survival.body(player)
	if not root or not character or player:GetAttribute("AuditHiddenUntil") ~= nil then return nil end
	local delta = anchor.Position - root.Position
	if delta.Magnitude > Config.ObjectiveRange then return nil end
	local params = RaycastParams.new()
	params.RespectCanCollide = true
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignored: { Instance } = { anchor }
	for _, person in pairs(connected) do if person.Character then table.insert(ignored, person.Character) end end
	params.FilterDescendantsInstances = ignored
	return if Workspace:Raycast(root.Position, delta, params) then nil else root
end

layout.override.Triggered:Connect(function(player: Player)
	local now = Workspace:GetServerTimeNow()
	if not allow(player, "objective", 0.55, now) then return end
	local current = session
	local root = reach(player, layout.overrideAnchor)
	local zone = if root then BuildingConfig.roomAt(root.Position.X, root.Position.Z) else nil
	if not current or not zone or zone.id ~= "Room13" or not Session.activateOverride(current, now) then return end
	layout.override.Enabled = false
	layout.setExit(true)
	terminalText.Text = "EVACUATION AUTHORIZED\nEMERGENCY EXIT OPEN"
	director.begin("Final", math.max(4, Config.threatLevel(current.threat)))
	update(now, true)
end)

layout.exit.Triggered:Connect(function(player: Player)
	local now = Workspace:GetServerTimeNow()
	if not allow(player, "objective", 0.55, now) then return end
	local current = session
	local root = reach(player, layout.exitAnchor)
	if not current or not root or root.Position.Z < layout.exitMinZ or math.abs(root.Position.X) >= layout.exitHalfWidth then return end
	if not Session.escape(current, player.UserId, now) then return end
	survival.escape(player)
	update(now, true)
end)

local function inDanger(): boolean
	local current = session
	if not current then return false end
	return (current.stage == "Encounter" and current.dangerous) or current.stage == "FinalOverride" or current.stage == "FinalEscape"
end

local function place(player: Player, character: Model, root: BasePart)
	local id = player.UserId
	local slot = slots[id]
	if not slot then return end
	local previous = lastCharacters[id]
	lastCharacters[id] = character
	local now = Workspace:GetServerTimeNow()
	if previous and previous ~= character and inDanger() then
		hiding.leave(player, now)
		survival.eliminate(player, false)
	end
	survival.attach(player, character, root, function()
		local diedAt = Workspace:GetServerTimeNow()
		hiding.leave(player, diedAt)
		if inDanger() and survival.eliminate(player) then update(diedAt, true) end
	end)
	character:PivotTo(spawn.CFrame * CFrame.new(spawnOffsets[slot] + Vector3.new(0, 3.5, 0)))
end

local function watch(player: Player)
	local id = player.UserId
	local occupied = {}
	for _, slot in pairs(slots) do occupied[slot] = true end
	for slot = 1, #spawnOffsets do
		if not occupied[slot] then slots[id] = slot; break end
	end
	slots[id] = slots[id] or id % #spawnOffsets + 1
	player.RespawnLocation = spawn
	local function onCharacter(character: Model)
		local root = character:WaitForChild("HumanoidRootPart", 5)
		RunService.Heartbeat:Wait()
		if connected[id] == player and player.Character == character and root and root:IsA("BasePart") then place(player, character, root) end
	end
	spawnConnections[id] = player.CharacterAdded:Connect(onCharacter)
	if player.Character then task.defer(onCharacter, player.Character) end
end

local function removePlayer(player: Player, now: number)
	local id = player.UserId
	hiding.leave(player, now)
	survival.leave(player)
	Round.disconnect(round, id)
	flashlights.remove(player)
	connected[id], slots[id], lastCharacters[id] = nil, nil, nil
	local connection = spawnConnections[id]
	if connection then connection:Disconnect(); spawnConnections[id] = nil end
end

local function addPlayer(player: Player)
	local id = player.UserId
	local prior = connected[id]
	if prior == player then return end
	local now = Workspace:GetServerTimeNow()
	if prior then removePlayer(prior, now) end
	connected[id] = player
	local current = session
	if not current then
		startSession(now)
	else
		survival.join(player, current.stage == "Audits" or current.stage == "Encounter")
		if survival.alive(player) then Round.connect(round, id) end
	end
	flashlights.add(player)
	watch(player)
	update(now, true)
end

replay.OnServerEvent:Connect(function(player: Player, expectedId: unknown)
	local now = Workspace:GetServerTimeNow()
	if not allow(player, "replay", 0.75, now) then return end
	local current = session
	if not current or expectedId ~= current.id or not current.finishedAt or now < current.finishedAt + Config.ReplayDelay then return end
	startSession(now)
	for _, other in pairs(connected) do
		local character = other.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if character and root and root:IsA("BasePart") then place(other, character, root) end
	end
	update(now, true)
end)

Players.PlayerAdded:Connect(addPlayer)
Players.PlayerRemoving:Connect(function(player: Player)
	if connected[player.UserId] ~= player then return end
	local now = Workspace:GetServerTimeNow()
	update(now)
	removePlayer(player, now)
	if next(connected) then
		update(now, true)
	else
		restoreWorld(now)
		Round.reset(round)
		survival.reset()
		session, chosen = nil, nil
		for _, cache in pairs(requestTimes) do table.clear(cache) end
	end
end)
for _, player in ipairs(Players:GetPlayers()) do addPlayer(player) end

while true do
	task.wait(Config.TickSeconds)
	update(Workspace:GetServerTimeNow())
end
