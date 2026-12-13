--!strict
local Battery = {}

type Rules = {
	MaxBattery: number,
	DrainSeconds: number,
	RechargePerSecond: number,
	ConsumeBattery: boolean,
}

function Battery.integrate(charge: number, enabled: boolean, phase: string, seconds: number, rules: Rules): number
	if not rules.ConsumeBattery then
		return rules.MaxBattery
	end
	if (phase == "Active" or phase == "Encounter" or phase == "FinalOverride" or phase == "FinalEscape") and enabled then
		return math.max(0, charge - math.max(0, seconds) * rules.MaxBattery / rules.DrainSeconds)
	elseif phase == "Preparation" or phase == "Intermission" then
		return math.min(rules.MaxBattery, charge + math.max(0, seconds) * rules.RechargePerSecond)
	end
	return charge
end

return Battery
