--!strict

local RoundManager = require("../src/server/RoundManager")
local AnomalyConfig = require("../src/shared/AnomalyConfig")
type Round = RoundManager.Round

local settings = table.clone(AnomalyConfig.Settings)
-- Stable short fixture for existing exact-deadline assertions.
settings.OrientationDuration = 3
settings.PreparationDuration = 3
settings.ShiftDuration = 60
settings.IntermissionDuration = 6
local rewards: { [string]: number } = {}
for id, category in pairs(AnomalyConfig.Categories) do
	rewards[id] = category.evidenceReward
end

local passes = 0

local function equal(actual: unknown, expected: unknown)
	assert(actual == expected, string.format("expected %s, got %s", tostring(expected), tostring(actual)))
end

local function test(name: string, run: () -> ())
	run()
	passes += 1
	print("PASS " .. name)
end

local function choose(): string
	return "ClockTime"
end

local function openAudit(count: number, answer: string?): Round
	local round = RoundManager.new(settings, rewards)
	for id = 1, count do
		RoundManager.connect(round, id)
	end
	RoundManager.advance(round, 100, choose)
	RoundManager.advance(round, round.deadline, function()
		return answer or choose()
	end)
	equal(round.phase, "Active")
	return round
end

local function report(round: Round, userId: number, category: string)
	equal(RoundManager.fileReport(round, userId, round.id, category, 105, nil), nil)
end

test("empty server stays idle and without an audit ID", function()
	local round = RoundManager.new(settings, rewards)
	equal(RoundManager.advance(round, 100, choose), false)
	equal(round.phase, "WaitingForPlayers")
	equal(round.id, 0)
end)

test("preparation admits arrivals and waits for its deadline", function()
	local round = RoundManager.new(settings, rewards)
	RoundManager.connect(round, 1)
	RoundManager.advance(round, 10, choose)
	RoundManager.connect(round, 2)
	equal(RoundManager.advance(round, 12.9, choose), false)
	equal(RoundManager.snapshot(round, 2, 12.9).timeRemaining, 1)
	RoundManager.advance(round, 13, choose)
	local snapshot = RoundManager.snapshot(round, 2, 13)
	equal(snapshot.eligible, true)
	equal(snapshot.total, 2)
	equal(snapshot.timeRemaining, 60)
end)

test("solo correct anomaly awards 20 after the phase ends", function()
	local round = openAudit(1)
	report(round, 1, "ClockTime")
	equal(round.evidence[1], 0)
	RoundManager.advance(round, 105, choose)
	equal(round.evidence[1], 20)
	equal(assert(round.team).success, true)
	equal(assert(round.results[1]).evidenceDelta, 20)
end)

test("correct normal room awards 15", function()
	local round = openAudit(1, "Normal")
	report(round, 1, "Normal")
	RoundManager.advance(round, 105, choose)
	equal(round.evidence[1], 15)
end)

test("incorrect reports deduct up to 5 and clamp at zero", function()
	for _, balance in { 0, 3, 20 } do
		local round = openAudit(1)
		round.evidence[1] = balance
		report(round, 1, "Normal")
		equal(round.evidence[1], balance)
		RoundManager.advance(round, 105, choose)
		equal(round.evidence[1], math.max(0, balance - 5))
		equal(assert(round.results[1]).evidenceDelta, -math.min(5, balance))
		equal(assert(round.team).success, false)
	end
end)

test("first report leaves investigation active and reveals no selected categories or results", function()
	local round = openAudit(2)
	round.evidence[2] = 10
	report(round, 1, "ClockTime")
	equal(RoundManager.advance(round, 105, choose), false)
	for id = 1, 2 do
		local snapshot = RoundManager.snapshot(round, id, 105)
		equal(snapshot.phase, "Active")
		equal(snapshot.filed, 1)
		equal(snapshot.total, 2)
		equal(snapshot.submitted, id == 1)
		equal(snapshot.answer, nil)
		equal(snapshot.personal, nil)
		equal(snapshot.team, nil)
		equal((snapshot :: any).report, nil)
		equal((snapshot :: any).participants, nil)
	end
	report(round, 2, "Normal")
	RoundManager.advance(round, 105, choose)
	equal(round.evidence[1], 20)
	equal(round.evidence[2], 5)
	equal(assert(round.team).correct, 1)
	equal(assert(round.team).incorrect, 1)
	equal(assert(round.team).missed, 0)
	equal(RoundManager.snapshot(round, 1, 105).answer, "ClockTime")
end)

test("four players can file at the same timestamp and finalize only once", function()
	local round = openAudit(4)
	for id = 1, 4 do
		report(round, id, "ClockTime")
		equal(RoundManager.advance(round, 105, choose), id == 4)
	end
	equal(assert(round.team).correct, 4)
	equal(assert(round.team).success, true)
	equal(RoundManager.advance(round, 105, choose), false)
	for id = 1, 4 do
		equal(round.evidence[id], 20)
	end
end)

test("timeouts reject boundary reports and mark every eligible non-reporter missed", function()
	local round = openAudit(3)
	report(round, 1, "ClockTime")
	assert(RoundManager.fileReport(round, 2, round.id, "Normal", round.deadline, nil))
	RoundManager.advance(round, round.deadline, choose)
	equal(assert(round.team).reason, "TimeExpired")
	equal(assert(round.team).missed, 2)
	equal(assert(round.results[2]).outcome, "Missed")
	equal(assert(round.results[2]).evidenceDelta, 0)
	equal(assert(round.team).success, false)
end)

test("invalid payloads, stale IDs, access denials, and duplicate reports leave state unchanged", function()
	local round = openAudit(2)
	for _, id in { 0, 2, math.huge, 0/0, "1", {} } do
		assert(RoundManager.fileReport(round, 1, id, "Normal", 105, nil))
	end
	for _, category in { "Unknown", 3, {} } do
		assert(RoundManager.fileReport(round, 1, round.id, category, 105, nil))
	end
	equal(RoundManager.fileReport(round, 1, round.id, nil, 105, nil), "Select a valid anomaly category.")
	equal(RoundManager.fileReport(round, 1, round.id, "Normal", 105, "Out of reach"), "Out of reach")
	equal(RoundManager.snapshot(round, 1, 105).filed, 0)
	report(round, 1, "ClockTime")
	assert(RoundManager.fileReport(round, 1, round.id, "Normal", 105, nil))
	equal(round.participants[1].report, "ClockTime")
end)

test("late arrivals and unfiled reconnects wait until the next audit", function()
	local round = openAudit(2)
	RoundManager.connect(round, 3)
	RoundManager.disconnect(round, 2)
	RoundManager.connect(round, 2)
	for id = 2, 3 do
		equal(RoundManager.snapshot(round, id, 105).eligible, false)
		assert(RoundManager.fileReport(round, id, round.id, "ClockTime", 105, nil))
	end
	report(round, 1, "ClockTime")
	RoundManager.advance(round, 105, choose)
	equal(assert(round.team).missed, 0)
	for _ = 1, 3 do
		RoundManager.advance(round, round.deadline, choose)
	end
	equal(round.phase, "Active")
	equal(round.id, 2)
	equal(RoundManager.snapshot(round, 3, 120).eligible, true)
	equal(RoundManager.snapshot(round, 2, 120).eligible, true)
end)

test("filed departures remain counted, and a reconnect cannot submit again", function()
	local round = openAudit(3)
	report(round, 1, "ClockTime")
	RoundManager.disconnect(round, 1)
	RoundManager.connect(round, 1)
	equal(RoundManager.snapshot(round, 1, 105).submitted, true)
	assert(RoundManager.fileReport(round, 1, round.id, "Normal", 105, nil))
	RoundManager.disconnect(round, 3)
	report(round, 2, "ClockTime")
	RoundManager.advance(round, 105, choose)
	equal(assert(round.team).correct, 2)
	equal(assert(round.team).missed, 0)
	equal(round.evidence[1], 20)
end)

test("all players leaving clears the audit and settles outstanding evidence once", function()
	local round = openAudit(2)
	report(round, 1, "ClockTime")
	RoundManager.disconnect(round, 1)
	RoundManager.disconnect(round, 2)
	RoundManager.advance(round, 105, choose)
	equal(round.phase, "WaitingForPlayers")
	equal(round.answer, nil)
	equal(round.evidence[1], 20)
	equal(RoundManager.advance(round, 500, choose), false)
	RoundManager.connect(round, 1)
	RoundManager.advance(round, 501, choose)
	equal(round.phase, "Preparation")
	equal(round.id, 2)
	equal(round.evidence[1], 20)
end)

test("late spectator sees a failed, empty audit if all eligible players leave without filing", function()
	local round = openAudit(1)
	RoundManager.connect(round, 2)
	RoundManager.disconnect(round, 1)
	RoundManager.advance(round, 106, choose)
	equal(round.phase, "Results")
	equal(assert(round.team).success, false)
	equal(assert(round.team).correct, 0)
	equal(assert(round.team).missed, 0)
end)

test("results, intermission and preparation use separate deadlines and reject stale hand-ins", function()
	local round = openAudit(1)
	report(round, 1, "ClockTime")
	RoundManager.advance(round, 105, choose)
	equal(round.deadline, 111)
	RoundManager.advance(round, 111, choose)
	equal(round.phase, "Intermission")
	equal(RoundManager.snapshot(round, 1, 111).timeRemaining, 6)
	assert(RoundManager.fileReport(round, 1, round.id, "Normal", 111, nil))
	RoundManager.advance(round, 117, choose)
	equal(round.phase, "Preparation")
	equal(RoundManager.snapshot(round, 1, 117).answer, nil)
	RoundManager.advance(round, 120, choose)
	assert(RoundManager.fileReport(round, 1, 1, "ClockTime", 121, nil))
	equal(RoundManager.snapshot(round, 1, 121).submitted, false)
	equal(round.evidence[1], 20)
end)

print(string.format("%d tests passed", passes))
