--!strict
local Config = {}

Config.FinalShift = 13
Config.Orientation = 30
Config.Preparation = 0
Config.Results = 3
Config.Intermission = 3
Config.FinalSeconds = 90
Config.ReplayDelay = 4
Config.TickSeconds = 0.15

-- The longest baseline route is about 40 seconds out and back at WalkSpeed 16.
Config.AuditTiers = { { through = 3, seconds = 52 }, { through = 8, seconds = 49 }, { through = 12, seconds = 47 } }
function Config.auditSeconds(shift: number): number
	for _, tier in ipairs(Config.AuditTiers) do
		if shift <= tier.through then return tier.seconds end
	end
	return Config.AuditTiers[#Config.AuditTiers].seconds
end

Config.Threat = {
	Initial = 0, Incorrect = 12, Missed = 8, CorrectAnomaly = -5, CorrectNormal = -3, Progression = 3,
	Levels = {
		{ minimum = 0, name = "Dormant", chance = 0 },
		{ minimum = 20, name = "Watching", chance = 0.28 },
		{ minimum = 40, name = "Disturbed", chance = 0.48 },
		{ minimum = 60, name = "Hostile", chance = 0.67 },
		{ minimum = 80, name = "Critical", chance = 0.85 },
	},
}
Config.Encounter = {
	Cooldown = 55, FirstDangerousShift = 5, MaximumWindows = 3,
	Warning = 3, SightingSeconds = 6, HostileSeconds = 23, CriticalSeconds = 28, Retreat = 2,
}
Config.Entity = {
	Detection = 35, FlashlightBonus = 6, MovementThreshold = 12, QuietFactor = 0.77,
	PatrolSpeed = 8, ChaseSpeed = 18, CriticalBonus = 1, SearchSeconds = 8, InvestigateSeconds = 3,
	Refresh = 0.85, Radius = 1.45, Height = 6, DamageRange = 3.1,
	SpawnClearance = 30, FinalSpawnClearance = 38,
}
Config.Survival = { Health = 100, Damage = 35, DamageCooldown = 2.25, Recovery = 8, CriticalRecovery = 3 }
Config.Hiding = { Duration = 8, ReuseDelay = 11, ExitGrace = 0.85, Range = 7 }
Config.ObjectiveRange = 8
Config.ExitSeconds = 0.6

function Config.threatLevel(value: number): number
	for index = #Config.Threat.Levels, 1, -1 do
		if value >= Config.Threat.Levels[index].minimum then return index end
	end
	return 1
end

return Config
