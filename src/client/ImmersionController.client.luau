--!strict
local ContextActionService = game:GetService("ContextActionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("AtmosphereConfig") :: ModuleScript)
local Zones = require(ReplicatedStorage:WaitForChild("BuildingConfig") :: ModuleScript).ById
local Audio = require(script.Parent:WaitForChild("HorrorAudio") :: ModuleScript)
local Panel = require(script.Parent:WaitForChild("AtmospherePanel") :: ModuleScript)
local settings = Config.Flashlight
local player = Players.LocalPlayer
local gui = player:WaitForChild("PlayerGui"):WaitForChild("Shift13HUD") :: ScreenGui
local remotes = ReplicatedStorage:WaitForChild("Shift13Remotes")
local toggle = remotes:WaitForChild("SetFlashlight") :: RemoteEvent
local aim = remotes:WaitForChild("FlashlightAim") :: UnreliableRemoteEvent
local cues = remotes:WaitForChild("AtmosphereCue") :: RemoteEvent

local preferences = {
	ambient = Config.Audio.AmbienceVolume,
	effects = Config.Audio.EffectsVolume,
	muted = Config.Audio.Muted,
	reduced = Config.DefaultReducedEffects,
	quality = Config.DefaultQuality,
	firstPerson = Config.Camera.FirstPerson,
	cameraMovement = Config.Camera.MovementEffects,
}

local originalMode = player.CameraMode
local originalMinZoom = player.CameraMinZoomDistance
local originalShadows = Lighting.GlobalShadows
local beams = Instance.new("Folder")
beams.Name = "Shift13LocalBeams"
beams.Parent = Workspace

local grade = Instance.new("ColorCorrectionEffect")
grade.Name = "Shift13Grade"
grade.Parent = Lighting
local bloom = Instance.new("BloomEffect")
bloom.Name = "Shift13Bloom"
bloom.Size = Config.Lighting.BloomSize
bloom.Threshold = Config.Lighting.BloomThreshold
bloom.Parent = Lighting

local audio = Audio.start(Config.Audio, Zones)
local phase = "WaitingForPlayers"
local cueLocations: { [string]: Vector3 } = {}
for _, definition in ipairs(Config.Director.Events) do
	local zone = definition.room and Zones[definition.room]
	cueLocations[definition.key] = Vector3.new(table.unpack(definition.position)) + (if zone then Vector3.new(zone.x, 0, zone.z) else Vector3.zero)
end
local connections: { RBXScriptConnection } = {}

local function alive(): boolean
	return player:GetAttribute("AuditStatus") == "Alive"
end

local function menuOpen(): boolean
	return gui:GetAttribute("AuditMenuOpen") == true or gui:GetAttribute("SettingsOpen") == true or gui:GetAttribute("SessionResultOpen") == true
end

local function requestToggle()
	if not menuOpen() and alive() then
		toggle:FireServer(player:GetAttribute("FlashlightEnabled") ~= true)
	end
end

local beamShadows = false
local function applyPreferences()
	local quality = Config.Quality[preferences.quality] or Config.Quality.Medium
	player.CameraMode = if preferences.firstPerson and alive() then Enum.CameraMode.LockFirstPerson else Enum.CameraMode.Classic
	player.CameraMinZoomDistance = if preferences.firstPerson then originalMinZoom else math.min(5, player.CameraMaxZoomDistance)
	Lighting.GlobalShadows = quality.shadows
	beamShadows = quality.beamShadows and not preferences.reduced
	local palette = if preferences.reduced then Config.Lighting.ReducedGrade else Config.Lighting.Grade
	grade.Contrast = palette.Contrast
	grade.Saturation = palette.Saturation
	local base = Color3.fromRGB(table.unpack(palette.Tint))
	local desync = gui:GetAttribute("RealityDesync") == true
	grade.TintColor = if desync and not preferences.reduced then base:Lerp(Color3.fromRGB(237, 178, 167), 0.23) else base
	audio.setDesync(desync and not preferences.reduced)
	bloom.Enabled = quality.bloom > 0 and not preferences.reduced
	bloom.Intensity = quality.bloom
	audio.setVolumes(preferences.ambient, preferences.effects, preferences.muted)
end

local panel: any
panel = Panel.mount(gui, preferences, Config.QualityOrder, requestToggle, function()
	applyPreferences()
	panel.refresh()
end)
applyPreferences()
panel.refresh()

local function currentPhase()
	local value = gui:GetAttribute("AuditPhase")
	if typeof(value) == "string" and value ~= phase then
		phase = value
		audio.setPhase(phase)
		if phase == "Encounter" or phase == "FinalOverride" or phase == "FinalEscape" then
			local camera = Workspace.CurrentCamera
			if camera then audio.playCue("ThreatWarning", camera.CFrame.Position, 0.6, Workspace:GetServerTimeNow() + 2) end
		end
	end
end
audio.setPhase(phase)
currentPhase()
table.insert(connections, gui:GetAttributeChangedSignal("AuditPhase"):Connect(currentPhase))
table.insert(connections, gui:GetAttributeChangedSignal("RealityDesync"):Connect(applyPreferences))
table.insert(connections, player:GetAttributeChangedSignal("AuditStatus"):Connect(applyPreferences))

table.insert(connections, cues.OnClientEvent:Connect(function(roundId: number, key: string, gain: number, sentAt: number)
	local location = cueLocations[key]
	local now = Workspace:GetServerTimeNow()
	if phase == "Active" and gui:GetAttribute("AuditRoundId") == roundId and location and now < sentAt + Config.Director.CueDuration then
		audio.playCue(key, location, gain, sentAt + Config.Director.CueDuration)
	end
end))

local lastEnabled = player:GetAttribute("FlashlightEnabled") == true
local function refreshBattery()
	local value = player:GetAttribute("FlashlightBattery")
	local charge = if typeof(value) == "number" then value else 100
	local enabled = player:GetAttribute("FlashlightEnabled") == true
	if enabled ~= lastEnabled then
		audio.playSwitch(enabled)
		lastEnabled = enabled
	end
	panel.setBattery(charge, enabled, settings.LowBattery)
end
refreshBattery()
table.insert(connections, player:GetAttributeChangedSignal("FlashlightEnabled"):Connect(refreshBattery))
table.insert(connections, player:GetAttributeChangedSignal("FlashlightBattery"):Connect(refreshBattery))

ContextActionService:BindAction("Shift13ToggleFlashlight", function(_, state)
	if state == Enum.UserInputState.Begin and not UserInputService:GetFocusedTextBox() and not menuOpen() then
		requestToggle()
		return Enum.ContextActionResult.Sink
	end
	return Enum.ContextActionResult.Pass
end, false, Enum.KeyCode.F, Enum.KeyCode.ButtonY)
ContextActionService:BindAction("Shift13Settings", function(_, state)
	if state == Enum.UserInputState.Begin and not UserInputService:GetFocusedTextBox() then
		panel.toggleSettings()
		return Enum.ContextActionResult.Sink
	end
	return Enum.ContextActionResult.Pass
end, false, Enum.KeyCode.G, Enum.KeyCode.ButtonL3)
table.insert(connections, UserInputService.InputBegan:Connect(function(input)
	if gui:GetAttribute("SettingsOpen") and (input.KeyCode == Enum.KeyCode.Q or input.KeyCode == Enum.KeyCode.ButtonB) then
		panel.setOpen(false)
	end
end))

type Beam = { part: Part, light: SpotLight, gain: number, direction: Vector3 }
type Peer = { desired: Vector3?, beam: Beam? }

local function makeBeam(name: string): Beam
	local part = Instance.new("Part")
	part.Name = name
	part.Size = Vector3.one * 0.12
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Transparency = 1
	part.Parent = beams
	local lamp = Instance.new("SpotLight")
	lamp.Name = "Flashlight"
	lamp.Face = Enum.NormalId.Front
	lamp.Range = settings.Range
	lamp.Angle = settings.Angle
	lamp.Brightness = 0
	lamp.Enabled = false
	lamp.Color = Color3.fromRGB(241, 247, 255)
	lamp.Parent = part
	return { part = part, light = lamp, gain = 0, direction = Vector3.zAxis }
end

local function headOf(owner: Player): BasePart?
	local model = owner.Character
	local humanoid = model and model:FindFirstChildOfClass("Humanoid")
	local head = model and model:FindFirstChild("Head")
	if humanoid and humanoid.Health > 0 and head and head:IsA("BasePart") and head:IsDescendantOf(Workspace) then
		return head
	end
	return nil
end

local function updateBeam(beam: Beam, position: Vector3, direction: Vector3, on: boolean, dt: number)
	local smoothing = 1 - math.exp(-settings.FadeSpeed * dt)
	beam.gain += ((if on then 1 else 0) - beam.gain) * smoothing
	beam.light.Enabled = beam.gain > 0.005
	if beam.light.Enabled then
		beam.light.Brightness = beam.gain * settings.Brightness
		local up = if math.abs(direction.Y) > 0.98 then Vector3.xAxis else Vector3.yAxis
		beam.part.CFrame = CFrame.lookAt(position, position + direction, up)
	end
end

local own = makeBeam("Self")
local peers: { [Player]: Peer } = {}
local function addPeer(other: Player)
	if other ~= player then
		peers[other] = {}
	end
end
for _, other in ipairs(Players:GetPlayers()) do addPeer(other) end
table.insert(connections, Players.PlayerAdded:Connect(addPeer))
table.insert(connections, Players.PlayerRemoving:Connect(function(other)
	local peer = peers[other]
	if peer and peer.beam then peer.beam.part:Destroy() end
	peers[other] = nil
end))
table.insert(connections, aim.OnClientEvent:Connect(function(other: Player, direction: Vector3)
	local peer = peers[other]
	if peer then peer.desired = direction end
end))

local rhythm = 0
local nextAim = 0
local sentAt = -math.huge
local lastLook = Vector3.zero
local previousMouseIcon: boolean? = nil

local function releasePointer(open: boolean)
	if open then
		if previousMouseIcon == nil then
			previousMouseIcon = UserInputService.MouseIconEnabled
		end
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		UserInputService.MouseIconEnabled = true
	elseif previousMouseIcon ~= nil then
		UserInputService.MouseIconEnabled = previousMouseIcon
		UserInputService.MouseBehavior = if preferences.firstPerson and alive() then Enum.MouseBehavior.LockCenter else Enum.MouseBehavior.Default
		previousMouseIcon = nil
	end
end

RunService:BindToRenderStep("Shift13Immersion", Enum.RenderPriority.Camera.Value + 5, function(dt)
	local camera = Workspace.CurrentCamera
	local head = headOf(player)
	if not camera then return end
	local frame = camera.CFrame
	local avatar = player.Character
	local humanoid = avatar and avatar:FindFirstChildOfClass("Humanoid")
	local moving = humanoid and humanoid.MoveDirection.Magnitude > 0.1 and humanoid.FloorMaterial ~= Enum.Material.Air
	local opened = menuOpen()
	releasePointer(opened)
	local restraint = preferences.reduced or opened or not alive()

	rhythm = (rhythm + dt * Config.Camera.BobSpeed) % (math.pi * 2)
	if head and moving and not restraint and preferences.firstPerson and preferences.cameraMovement then
		camera.CFrame = frame * CFrame.new(0, math.sin(rhythm) * Config.Camera.BobHeight, 0)
	end

	local now = Workspace:GetServerTimeNow()
	audio.tick(now)
	local enabled = head ~= nil and player:GetAttribute("FlashlightEnabled") == true
	local look = frame.LookVector
	if not restraint then
		look = (look + frame.RightVector * (math.sin(now * 2.25) * Config.Camera.BeamSway)).Unit
	end
	if head then
		if own.light.Shadows ~= beamShadows then
			own.light.Shadows = beamShadows
		end
		local origin = if preferences.firstPerson then frame.Position else head.Position
		updateBeam(own, origin + look * 0.23, look, enabled, dt)
	else
		own.gain = 0
		own.light.Enabled = false
	end
	if enabled and now >= nextAim and (look:Dot(lastLook) < 0.998 or now - sentAt >= settings.AimRefresh) then
		nextAim = now + settings.AimInterval
		sentAt = now
		lastLook = look
		aim:FireServer(look)
	end

	for other, peer in pairs(peers) do
		local otherHead = headOf(other)
		local visible = otherHead ~= nil and other:GetAttribute("FlashlightEnabled") == true
		if otherHead and visible and not peer.beam then
			local beam = makeBeam("Player_" .. other.UserId)
			beam.direction = peer.desired or otherHead.CFrame.LookVector
			peer.beam = beam
		end
		local beam = peer.beam
		if beam and otherHead then
			beam.direction = beam.direction:Lerp(peer.desired or otherHead.CFrame.LookVector, 1 - math.exp(-10 * dt))
			local direction = if beam.direction.Magnitude > 0.01 then beam.direction.Unit else otherHead.CFrame.LookVector
			updateBeam(beam, otherHead.Position + direction * 0.35, direction, visible, dt)
		end
		if beam and (not otherHead or (not visible and beam.gain <= 0.005)) then
			beam.part:Destroy()
			peer.beam = nil
			peer.desired = nil
		end
	end
end)

script.Destroying:Connect(function()
	RunService:UnbindFromRenderStep("Shift13Immersion")
	ContextActionService:UnbindAction("Shift13ToggleFlashlight")
	ContextActionService:UnbindAction("Shift13Settings")
	for _, connection in ipairs(connections) do connection:Disconnect() end
	audio.destroy()
	beams:Destroy()
	grade:Destroy()
	bloom:Destroy()
	releasePointer(false)
	player.CameraMode = originalMode
	player.CameraMinZoomDistance = originalMinZoom
	Lighting.GlobalShadows = originalShadows
end)
