--!strict
-- Roblox integration for the authoritative round, terminal, and player lifecycle.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local AnomalyConfig = require(ReplicatedStorage:WaitForChild("AnomalyConfig") :: ModuleScript)
local OfficeManager = require(script.Parent:WaitForChild("OfficeManager") :: ModuleScript)
local RoundManager = require(script.Parent:WaitForChild("RoundManager") :: ModuleScript)

local AtmosphereConfig = require(ReplicatedStorage:WaitForChild("AtmosphereConfig") :: ModuleScript)
local FlashlightService = require(script.Parent.FlashlightService)
local AtmosphereDirector = require(script.Parent.AtmosphereDirector)

local settings = AnomalyConfig.Settings
local rewards: { [string]: number } = {}
for id, category in pairs(AnomalyConfig.Categories) do
	rewards[id] = category.evidenceReward
end

local round = RoundManager.new(settings, rewards)
local connected: { [number]: Player } = {}
local spawnSlots: { [number]: number } = {}
local characterConnections: { [number]: RBXScriptConnection } = {}
local SPAWN_OFFSETS = {
	Vector3.new(-3, 0, -3), Vector3.new(3, 0, -3),
	Vector3.new(-3, 0, 1), Vector3.new(3, 0, 1),
}
local rng = Random.new()
local lastSeconds = -1

local remotes = ReplicatedStorage:FindFirstChild("Shift13Remotes")
if not remotes then
	remotes = Instance.new("Folder")
	remotes.Name = "Shift13Remotes"
	remotes.Parent = ReplicatedStorage
end
local remotesFolder = remotes :: Folder

local function getRemote(name: string): RemoteEvent
	local existing = remotesFolder:FindFirstChild(name)
	if existing then
		assert(existing:IsA("RemoteEvent"), name .. " must be a RemoteEvent")
		return existing
	end
	local remote = Instance.new("RemoteEvent")
	remote.Name = name
	remote.Parent = remotesFolder
	return remote
end

local stateUpdate = getRemote("ShiftStateUpdate")
local submitReport = getRemote("SubmitReport")
local requestTerminal = getRemote("RequestTerminalUI")
local requestSnapshot = getRemote("RequestShiftState")
local flashlights = FlashlightService.start(remotesFolder)
local updateAtmosphere = AtmosphereDirector.start(remotesFolder, AtmosphereConfig.Director)

OfficeManager.EnsureEnvironment()
OfficeManager.SetBaseline()
local auditSpawn = OfficeManager.GetSpawnLocation()
local terminalPrompt = OfficeManager.GetTerminalPrompt()
if terminalPrompt then
	terminalPrompt.MaxActivationDistance = settings.MaxReportDistance
	terminalPrompt.Enabled = false
end

local function chooseAnswer(): string
	if rng:NextNumber() >= settings.AnomalyProbability then
		return "Normal"
	end
	local categories = AnomalyConfig.ActiveAnomalyTypes
	return categories[rng:NextInteger(1, #categories)]
end

local function sendState(player: Player, now: number, notice: string?, openAudit: boolean?)
	stateUpdate:FireClient(player, RoundManager.snapshot(round, player.UserId, now), notice, openAudit)
end

local function update(now: number, forceBroadcast: boolean?)
	local changed = RoundManager.advance(round, now, chooseAnswer)
	flashlights.step(now, round.phase, round.id)
	updateAtmosphere(now, round.phase, round.id)
	if changed then
		if round.phase == "Active" then
			OfficeManager.ApplyAnomaly(assert(round.answer))
		else
			OfficeManager.SetBaseline()
		end
		if terminalPrompt then
			terminalPrompt.Enabled = round.phase == "Active"
		end
	end

	local seconds = RoundManager.secondsRemaining(round, now)
	if changed or forceBroadcast or seconds ~= lastSeconds then
		lastSeconds = seconds
		for _, player in pairs(connected) do
			sendState(player, now)
		end
	end
end

-- Separate limits let a snapshot or prompt request leave room to file a report.
-- Keys are UserIds, so reconnecting does not clear the throttles.
local lastReport: { [number]: number } = {}
local lastTerminal: { [number]: number } = {}
local lastSnapshot: { [number]: number } = {}

local function acceptRequest(player: Player, bucket: { [number]: number }, interval: number, now: number): boolean
	local userId = player.UserId
	if connected[userId] ~= player or player.Parent ~= Players then
		return false
	end
	local previous = bucket[userId]
	if previous and now - previous < interval then
		return false
	end
	bucket[userId] = now
	return true
end

local function terminalAccessError(player: Player): string?
	local screen = terminalPrompt and terminalPrompt.Parent
	if not screen or not screen:IsA("BasePart") or not screen:IsDescendantOf(Workspace) then
		return "The audit terminal is unavailable."
	end

	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not character or not character:IsDescendantOf(Workspace) or not humanoid or humanoid.Health <= 0
		or not root or not root:IsA("BasePart") then
		return "Wait for your character to respawn before using the terminal."
	end
	if not ((root.Position - screen.Position).Magnitude <= settings.MaxReportDistance) then
		return "Approach the physical audit terminal to file your report."
	end
	return nil
end

submitReport.OnServerEvent:Connect(function(player: Player, roundId: unknown, category: unknown)
	local now = Workspace:GetServerTimeNow()
	if not acceptRequest(player, lastReport, settings.ReportRequestInterval, now) then
		return
	end
	update(now)
	local message = RoundManager.fileReport(round, player.UserId, roundId, category, now, terminalAccessError(player))
	if message then
		sendState(player, now, message)
	else
		update(now, true)
	end
end)

local function useTerminal(player: Player)
	local now = Workspace:GetServerTimeNow()
	if not acceptRequest(player, lastTerminal, settings.TerminalRequestInterval, now) then
		return
	end
	update(now)
	local snapshot = RoundManager.snapshot(round, player.UserId, now)
	local message: string?
	if round.phase ~= "Active" then
		message = "The terminal opens during the active audit."
	elseif snapshot.submitted then
		message = "Report submitted. Awaiting audit results."
	elseif not snapshot.eligible then
		message = "You can file a report in the next audit."
	else
		message = terminalAccessError(player)
	end
	if message then
		sendState(player, now, message)
	else
		sendState(player, now, nil, true)
	end
end

requestTerminal.OnServerEvent:Connect(useTerminal)
if terminalPrompt then
	terminalPrompt.Triggered:Connect(useTerminal)
end

-- The client requests its first snapshot after connecting its listeners.
requestSnapshot.OnServerEvent:Connect(function(player: Player)
	local now = Workspace:GetServerTimeNow()
	if acceptRequest(player, lastSnapshot, settings.SnapshotRequestInterval, now) then
		update(now)
		sendState(player, now)
	end
end)

local function connectCharacterSpawn(player: Player)
	local spawn = auditSpawn
	if not spawn then
		return
	end

	local userId = player.UserId
	local occupied: { [number]: boolean } = {}
	for _, slot in pairs(spawnSlots) do
		occupied[slot] = true
	end
	local slot = userId % #SPAWN_OFFSETS + 1
	for candidate = 1, #SPAWN_OFFSETS do
		if not occupied[candidate] then
			slot = candidate
			break
		end
	end
	spawnSlots[userId] = slot
	player.RespawnLocation = spawn
	local target = spawn.CFrame * CFrame.new(SPAWN_OFFSETS[slot] + Vector3.new(0, 3.5, 0))

	local function placeCharacter(character: Model)
		local root = character:WaitForChild("HumanoidRootPart", 5)
		RunService.Heartbeat:Wait()
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if root and humanoid and humanoid.Health > 0 and connected[userId] == player
			and player.Character == character and character:IsDescendantOf(Workspace) then
			character:PivotTo(target)
		end
	end

	characterConnections[userId] = player.CharacterAdded:Connect(placeCharacter)
	if player.Character then
		task.defer(placeCharacter, player.Character)
	end
end

local function disconnectCharacterSpawn(userId: number)
	local connection = characterConnections[userId]
	if connection then
		connection:Disconnect()
		characterConnections[userId] = nil
	end
	spawnSlots[userId] = nil
end

local function addPlayer(player: Player)
	if connected[player.UserId] == player then
		return
	end
	local now = Workspace:GetServerTimeNow()
	update(now)
	if connected[player.UserId] then
		RoundManager.disconnect(round, player.UserId)
		disconnectCharacterSpawn(player.UserId)
	end
	connected[player.UserId] = player
	RoundManager.connect(round, player.UserId)
	connectCharacterSpawn(player)
	flashlights.add(player)
	update(now, true)
end

Players.PlayerAdded:Connect(addPlayer)
Players.PlayerRemoving:Connect(function(player: Player)
	if connected[player.UserId] ~= player then
		return
	end
	local now = Workspace:GetServerTimeNow()
	update(now)
	connected[player.UserId] = nil
	flashlights.remove(player)
	disconnectCharacterSpawn(player.UserId)
	RoundManager.disconnect(round, player.UserId)
	update(now, true)
end)

for _, player in ipairs(Players:GetPlayers()) do
	addPlayer(player)
end

-- All phase boundaries use one deadline clock. There are no queued round callbacks.
while true do
	task.wait(0.2)
	if round.phase ~= "WaitingForPlayers" then
		update(Workspace:GetServerTimeNow())
	end
end
