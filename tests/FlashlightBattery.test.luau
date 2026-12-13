--!strict
local Battery = require("../src/server/FlashlightBattery")
local Config = require("../src/shared/AtmosphereConfig")
local rules = Config.Flashlight

local function near(actual: number, expected: number)
	assert(math.abs(actual - expected) < 1e-6, string.format("Expected %.6f, received %.6f", expected, actual))
end

near(Battery.integrate(100, true, "Active", 60, rules), 100 - 100/3)
near(Battery.integrate(100, true, "Active", 180, rules), 0)
near(Battery.integrate(100, true, "Active", 280, rules), 0)
near(Battery.integrate(72, false, "Active", 60, rules), 72)
near(Battery.integrate(72, true, "Results", 6, rules), 72)
near(Battery.integrate(72, true, "WaitingForPlayers", 60, rules), 72)
near(Battery.integrate(30, true, "Preparation", 3, rules), 30 + rules.RechargePerSecond * 3)
near(Battery.integrate(30, false, "Intermission", 6, rules), 30 + rules.RechargePerSecond * 6)
near(Battery.integrate(99, true, "Intermission", 6, rules), 100)
near(Battery.integrate(57, true, "Active", -1, rules), 57)

local accessibility = table.clone(rules)
accessibility.ConsumeBattery = false
near(Battery.integrate(0, true, "Active", 500, accessibility), 100)
near(Battery.integrate(0, false, "WaitingForPlayers", 0, accessibility), 100)

local charge = 100
local lowReached = false
for _ = 1, 12 do
	charge = Battery.integrate(charge, true, "Active", 60, rules)
	lowReached = lowReached or charge <= rules.LowBattery
	charge = Battery.integrate(charge, false, "Intermission", 6, rules)
	charge = Battery.integrate(charge, false, "Preparation", 3, rules)
end
assert(lowReached, "Normal round timings must allow the low-battery warning to appear")
near(Battery.integrate(72, true, "Encounter", 18, rules), 62)
near(Battery.integrate(72, true, "FinalOverride", 18, rules), 62)
near(Battery.integrate(72, true, "FinalEscape", 18, rules), 62)
print("16 flashlight battery checks passed")
