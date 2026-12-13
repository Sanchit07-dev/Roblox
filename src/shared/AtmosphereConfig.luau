--!strict
-- Tune atmosphere independently of reportable anomalies and scoring.
local Config = {}

Config.Flashlight = {
	Range = 45,
	Brightness = 2.5,
	Angle = 55,
	MaxBattery = 100,
	DrainSeconds = 180,
	RechargePerSecond = 1.8,
	LowBattery = 20,
	ConsumeBattery = true,
	FadeSpeed = 13,
	AimInterval = 0.15,
	AimRefresh = 0.8,
	ToggleCooldown = 0.3,
}

Config.Camera = {
	FirstPerson = true,
	MovementEffects = true,
	BobHeight = 0.021,
	BobSpeed = 10,
	BeamSway = 0.022,
}

Config.Lighting = {
	ClockTime = 0.75,
	Ambient = {79, 87, 104},
	OutdoorAmbient = {31, 36, 48},
	Brightness = 1.55,
	Exposure = -0.05,
	FogColor = {27, 32, 42},
	FogStart = 28,
	FogEnd = 128,
	EmergencyColor = {255, 163, 92},
	EmergencyBrightness = 0.55,
	FluorescentColor = {218, 234, 255},
	FluorescentBrightness = 2.15,
	BloomSize = 19,
	BloomThreshold = 1.3,
	Grade = { Contrast = 0.13, Saturation = -0.26, Tint = {226, 238, 255} },
	ReducedGrade = { Contrast = 0.035, Saturation = -0.12, Tint = {249, 250, 255} },
}

Config.DefaultQuality = "Medium"
Config.DefaultReducedEffects = false
Config.QualityOrder = {"Low", "Medium", "High"}
Config.Quality = {
	Low = { shadows = false, beamShadows = false, bloom = 0 },
	Medium = { shadows = true, beamShadows = false, bloom = 0.11 },
	High = { shadows = true, beamShadows = true, bloom = 0.20 },
}

Config.Audio = {
	AmbienceVolume = 0.60,
	EffectsVolume = 0.55,
	Muted = false,
	PhaseFade = 0.85,
	FadeGain = {WaitingForPlayers = 0.35, Preparation = 0.65, Active = 1, Results = 0.35, Intermission = 0.5},
	-- Put only permissioned Roblox audio asset IDs here. Blank entries are silent.
	Assets = {
		FluorescentHum = "", Ventilation = "", Drone = "", Machinery = "",
		ClockTick = "", ElectricalBuzz = "", TerminalFan = "",
		Footsteps = "", Knock = "", MetalImpact = "", Interference = "",
		StorageVent = "", BreakRoomHum = "", SecurityHum = "", Room13Tone = "",
		Whisper = "", Telephone = "", DoorCreak = "",
		FlashlightOn = "", FlashlightOff = "", ThreatWarning = "",
	} :: { [string]: string },
	Loops = {
		{ key = "FluorescentHum", volume = 0.19, position = {0, 16, 0} },
		{ key = "Ventilation", volume = 0.16, position = {-12, 13, 9} },
		{ key = "Drone", volume = 0.11 },
		{ key = "Machinery", volume = 0.13, position = {-4, 8, -20}, room = "MainCorridor" },
		{ key = "ClockTick", volume = 0.16, position = {0, 13.5, -15} },
		{ key = "ElectricalBuzz", volume = 0.12, position = {-12, 9, -7} },
		{ key = "TerminalFan", volume = 0.13, position = {0, 9, -6} },
		{ key = "StorageVent", volume = 0.16, position = {-14, 11, 13}, room = "StorageRoom" },
		{ key = "BreakRoomHum", volume = 0.12, position = {10, 8, -17}, room = "BreakRoom" },
		{ key = "SecurityHum", volume = 0.15, position = {4, 9, -13}, room = "SecurityOffice" },
		{ key = "Room13Tone", volume = 0.11, position = {12, 10, -13}, room = "Room13" },
	},
	EmitterRange = 45,
	CueVolume = 0.35,
	FlashlightVolume = 0.27,
}

Config.Director = {
	-- Once an event starts, another cannot start before its maximum duration plus the cooldown.
	CueDuration = 3.0,
	Cooldown = 4.0,
	Progression = {
		{ last = 2, min = 19, max = 27, probability = 0.75, gain = 0.58 },
		{ last = 4, min = 16, max = 24, probability = 0.82, gain = 0.68 },
		{ last = 6, min = 13, max = 21, probability = 0.88, gain = 0.78 },
		{ last = 8, min = 11, max = 18, probability = 0.92, gain = 0.88 },
		{ last = 12, min = 9, max = 15, probability = 0.96, gain = 1 },
	},
	-- The director never modifies reportable lighting, furniture, audio emitters or props.
	Events = {
		{ key = "Footsteps", weight = 22, minShift = 1, position = {0, 7, 38}, room = "MainCorridor" },
		{ key = "Knock", weight = 19, minShift = 1, position = {4, 9, 20}, room = "MainCorridor" },
		{ key = "MetalImpact", weight = 14, minShift = 2, position = {-3, 7, -45}, room = "MainCorridor" },
		{ key = "DoorCreak", weight = 12, minShift = 2, position = {-5, 9, 34}, room = "MainCorridor" },
		{ key = "Interference", weight = 10, minShift = 3, position = {4, 9, 0}, room = "MainCorridor" },
		{ key = "Whisper", weight = 8, minShift = 4, position = {3, 9, -18}, room = "MainCorridor" },
		{ key = "Telephone", weight = 7, minShift = 5, position = {-5, 8, 52}, room = "MainCorridor" },
	},
}

return Config
