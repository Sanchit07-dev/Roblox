--!strict
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")

local Audio = {}

local function configuredId(assets: { [string]: string }, key: string): string?
	local id = assets[key]
	if id and string.match(id, "^rbxassetid://[1-9]%d*$") then
		return id
	end
	return nil
end

local function emitter(parent: Instance, name: string, position: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.one * 0.2
	part.Position = position
	part.Parent = parent
	return part
end

local function sound(parent: Instance, name: string, group: SoundGroup, range: number): Sound
	local instance = Instance.new("Sound")
	instance.Name = name
	instance.SoundGroup = group
	instance.RollOffMode = Enum.RollOffMode.InverseTapered
	instance.RollOffMinDistance = 4
	instance.RollOffMaxDistance = range
	instance.Parent = parent
	return instance
end

function Audio.start(config: any, zones: any)
	local worldFolder = Instance.new("Folder")
	worldFolder.Name = "Shift13LocalAudio"
	worldFolder.Parent = Workspace
	local soundFolder = Instance.new("Folder")
	soundFolder.Name = "Shift13LocalSounds"
	soundFolder.Parent = SoundService
	-- SoundGroups belong directly in SoundService.
	local ambience = Instance.new("SoundGroup")
	ambience.Name = "Shift13Ambience"
	ambience.Parent = SoundService
	local pitch = Instance.new("PitchShiftSoundEffect")
	pitch.Octave, pitch.Enabled = 0.84, false
	pitch.Parent = ambience
	local effects = Instance.new("SoundGroup")
	effects.Name = "Shift13Effects"
	effects.Parent = SoundService
	local eventPart = emitter(worldFolder, "CueLocation", Vector3.zero)
	local cue = sound(eventPart, "AtmosphereCue", effects, config.EmitterRange)
	local click = sound(soundFolder, "FlashlightSwitch", effects, config.EmitterRange)
	local cueEndsAt = 0
	local phaseTween: Tween? = nil
	local phaseGain = Instance.new("NumberValue")
	phaseGain.Value = 0
	local loops: { { sound: Sound, gain: number } } = {}

	for _, def in ipairs(config.Loops) do
		local id = configuredId(config.Assets, def.key)
		if id then
			local zone = def.room and zones[def.room]
			local offset = if zone then Vector3.new(zone.x, 0, zone.z) else Vector3.zero
			local parent = if def.position then emitter(worldFolder, def.key, Vector3.new(table.unpack(def.position)) + offset) else soundFolder
			local loop = sound(parent, def.key, ambience, config.EmitterRange)
			loop.SoundId = id
			loop.Looped = true
			loop.Volume = 0
			table.insert(loops, { sound = loop, gain = def.volume })
			loop:Play()
		end
	end
	local gainConnection = phaseGain.Changed:Connect(function(gain: number)
		for _, entry in ipairs(loops) do
			entry.sound.Volume = entry.gain * gain
		end
	end)

	return {
		setDesync = function(enabled: boolean)
			pitch.Enabled = enabled
		end,
		setVolumes = function(ambientVolume: number, effectVolume: number, muted: boolean)
			ambience.Volume = if muted then 0 else ambientVolume
			effects.Volume = if muted then 0 else effectVolume
		end,
		setPhase = function(phase: string)
			if phase ~= "Active" then
				cue:Stop()
				cueEndsAt = 0
			end
			if phaseTween then
				phaseTween:Cancel()
				phaseTween:Destroy()
			end
			phaseTween = TweenService:Create(phaseGain, TweenInfo.new(config.PhaseFade), { Value = config.FadeGain[phase] or 0.35 })
			phaseTween:Play()
		end,
		playCue = function(key: string, position: Vector3, gain: number, deadline: number)
			local id = configuredId(config.Assets, key)
			if not id then
				return
			end
			cue:Stop()
			eventPart.Position = position
			cue.Volume = config.CueVolume * gain
			cue.SoundId = id
			cueEndsAt = deadline
			cue:Play()
		end,
		playSwitch = function(enabled: boolean)
			local id = configuredId(config.Assets, if enabled then "FlashlightOn" else "FlashlightOff")
			if id then
				click:Stop()
				click.SoundId = id
				click.Volume = config.FlashlightVolume
				click:Play()
			end
		end,
		tick = function(now: number)
			if cueEndsAt > 0 and now >= cueEndsAt then
				cue:Stop()
				cueEndsAt = 0
			end
		end,
		destroy = function()
			gainConnection:Disconnect()
			if phaseTween then
				phaseTween:Cancel()
				phaseTween:Destroy()
			end
			phaseGain:Destroy()
			worldFolder:Destroy()
			soundFolder:Destroy()
			ambience:Destroy()
			effects:Destroy()
		end,
	}
end

return Audio
