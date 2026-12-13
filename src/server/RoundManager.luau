--!strict
-- Round rules and client snapshots. This module has no Roblox service dependencies.

local RoundManager = {}

type Phase = "WaitingForPlayers" | "Preparation" | "Active" | "Results" | "Intermission"
type Rules = {
	OrientationDuration: number,
	PreparationDuration: number,
	ShiftDuration: number,
	ResultsDuration: number,
	IntermissionDuration: number,
	IncorrectPenalty: number,
}
type Participant = { eligible: boolean, report: string? }
type PersonalResult = { outcome: "Correct" | "Incorrect" | "Missed", evidenceDelta: number }
type TeamResult = { correct: number, incorrect: number, missed: number, success: boolean, reason: string }
export type Round = {
	phase: Phase,
	id: number,
	shift: number,
	durationFor: ((number) -> number)?,
	deadline: number,
	oriented: boolean,
	answer: string?,
	online: { [number]: boolean },
	evidence: { [number]: number },
	participants: { [number]: Participant },
	results: { [number]: PersonalResult },
	team: TeamResult?,
	rules: Rules,
	rewards: { [string]: number },
}

function RoundManager.new(rules: Rules, rewards: { [string]: number }, durationFor: ((number) -> number)?): Round
	return {
		phase = "WaitingForPlayers",
		id = 0,
		shift = 0,
		durationFor = durationFor,
		deadline = 0,
		oriented = false,
		answer = nil,
		online = {},
		evidence = {},
		participants = {},
		results = {},
		team = nil,
		rules = rules,
		rewards = rewards,
	}
end

function RoundManager.reset(round: Round)
	round.phase, round.shift, round.deadline, round.oriented = "WaitingForPlayers", 0, 0, false
	round.answer, round.team = nil, nil
	table.clear(round.online)
	table.clear(round.evidence)
	table.clear(round.participants)
	table.clear(round.results)
end

function RoundManager.connect(round: Round, userId: number)
	round.online[userId] = true
	round.evidence[userId] = round.evidence[userId] or 0
end

function RoundManager.disconnect(round: Round, userId: number)
	round.online[userId] = nil
	local participant = round.participants[userId]
	if participant then
		participant.eligible = false
	end
end

-- Filed reports stay in the audit after departure. An unfiled departure is excused.
local function reportCounts(round: Round): (number, number)
	local filed, total = 0, 0
	for _, participant in pairs(round.participants) do
		if participant.report then
			filed += 1
			total += 1
		elseif participant.eligible then
			total += 1
		end
	end
	return filed, total
end

local function startPreparation(round: Round, now: number)
	round.id += 1
	round.shift += 1
	round.phase = "Preparation"
	round.deadline = now + (if round.oriented then round.rules.PreparationDuration else round.rules.OrientationDuration)
	round.answer = nil
	round.team = nil
	table.clear(round.participants)
	table.clear(round.results)
end

local function finish(round: Round, now: number, reason: string)
	round.phase = "Results"
	round.deadline = now + round.rules.ResultsDuration
	local correct, incorrect, missed = 0, 0, 0
	for userId, participant in pairs(round.participants) do
		local report = participant.report
		if report then
			local oldBalance = round.evidence[userId]
			if report == round.answer then
				correct += 1
				local reward = round.rewards[report]
				round.evidence[userId] = oldBalance + reward
				round.results[userId] = { outcome = "Correct", evidenceDelta = reward }
			else
				incorrect += 1
				local balance = math.max(0, oldBalance - round.rules.IncorrectPenalty)
				round.evidence[userId] = balance
				round.results[userId] = { outcome = "Incorrect", evidenceDelta = balance - oldBalance }
			end
		elseif participant.eligible then
			missed += 1
			round.results[userId] = { outcome = "Missed", evidenceDelta = 0 }
		end
	end
	round.team = {
		correct = correct,
		incorrect = incorrect,
		missed = missed,
		success = correct > 0 and incorrect == 0 and missed == 0,
		reason = reason,
	}
end

-- Called from a single server clock and after attendance/report changes. No yields.
function RoundManager.advance(round: Round, now: number, chooseAnswer: () -> string): boolean
	local previous = round.phase
	if next(round.online) == nil then
		if previous == "Active" then
			-- Settle any accepted reports for same-server reconnects, then clear the room.
			finish(round, now, "Empty")
		end
		if previous ~= "WaitingForPlayers" then
			round.phase = "WaitingForPlayers"
			round.deadline = 0
			round.answer = nil
			round.team = nil
			table.clear(round.participants)
			table.clear(round.results)
		end
	elseif previous == "WaitingForPlayers" then
		startPreparation(round, now)
	elseif previous == "Preparation" and now >= round.deadline then
		for userId in pairs(round.online) do
			round.participants[userId] = { eligible = true, report = nil }
		end
		round.answer = chooseAnswer()
		round.phase = "Active"
		round.oriented = true
		local duration = round.durationFor
		round.deadline = now + (if duration then duration(round.shift) else round.rules.ShiftDuration)
	elseif previous == "Active" then
		local filed, total = reportCounts(round)
		if now >= round.deadline then
			finish(round, now, "TimeExpired")
		elseif filed == total then
			finish(round, now, "AllReportsFiled")
		end
	elseif previous == "Results" and now >= round.deadline then
		round.phase = "Intermission"
		round.deadline = now + round.rules.IntermissionDuration
	elseif previous == "Intermission" and now >= round.deadline then
		startPreparation(round, now)
	end
	return round.phase ~= previous
end

function RoundManager.fileReport(
	round: Round,
	userId: number,
	roundId: unknown,
	category: unknown,
	now: number,
	accessError: string?
): string?
	if typeof(roundId) ~= "number" or roundId ~= round.id then
		return "That audit has ended or the audit ID is invalid."
	end
	if typeof(category) ~= "string" or round.rewards[category] == nil then
		return "Select a valid anomaly category."
	end
	if round.phase ~= "Active" or now >= round.deadline then
		return "Reports are only accepted during an active audit."
	end
	local participant = round.participants[userId]
	if participant and participant.report then
		return "Your report is already filed for this audit."
	end
	if not round.online[userId] or not participant or not participant.eligible then
		return "Wait for the next audit to file a report."
	end
	if accessError then
		return accessError
	end
	participant.report = category
	return nil
end

function RoundManager.secondsRemaining(round: Round, now: number): number
	return math.max(0, math.ceil(round.deadline - now))
end

function RoundManager.snapshot(round: Round, userId: number, now: number)
	local participant = round.participants[userId]
	local filed, total = reportCounts(round)
	local hasResults = round.phase == "Results" or round.phase == "Intermission"
	return {
		phase = round.phase,
		roundId = round.id,
		orienting = round.phase == "Preparation" and not round.oriented,
		timeRemaining = RoundManager.secondsRemaining(round, now),
		evidence = round.evidence[userId] or 0,
		filed = filed,
		total = total,
		eligible = round.phase == "Active" and participant ~= nil and participant.eligible,
		submitted = participant ~= nil and participant.report ~= nil,
		answer = if hasResults then round.answer else nil,
		personal = if hasResults then round.results[userId] else nil,
		team = if hasResults then round.team else nil,
	}
end

return RoundManager
