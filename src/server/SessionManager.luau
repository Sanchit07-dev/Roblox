--!strict
-- Session decisions and accounting are independent of Roblox services.
local Session = {}
export type Stage = "Audits" | "Encounter" | "FinalOverride" | "FinalEscape" | "Victory" | "Defeat"
type Totals = { shifts: number, correct: number, incorrect: number, missed: number, earned: number, survived: number }
export type State = {
	id: number, stage: Stage, startedAt: number, deadline: number, finishedAt: number?,
	threat: number, seenRound: number, windows: number, lastWindow: number, dangerous: boolean, finalReached: boolean,
	escaped: { [number]: boolean }, totals: Totals,
}

function Session.new(id: number, now: number, initial: number): State
	return {
		id = id, stage = "Audits", startedAt = now, deadline = 0,
		threat = math.clamp(initial, 0, 100), seenRound = 0, windows = 0, lastWindow = -math.huge, dangerous = false, finalReached = false,
		escaped = {}, totals = { shifts = 0, correct = 0, incorrect = 0, missed = 0, earned = 0, survived = 0 },
	}
end

function Session.settle(state: State, roundId: number, answer: string?, team: { correct: number, incorrect: number, missed: number },
	earned: number, rules: { Incorrect: number, Missed: number, CorrectAnomaly: number, CorrectNormal: number, Progression: number }): boolean
	if state.stage ~= "Audits" or roundId <= state.seenRound then return false end
	state.seenRound = roundId
	local totals = state.totals
	totals.shifts += 1
	totals.correct += team.correct
	totals.incorrect += team.incorrect
	totals.missed += team.missed
	totals.earned += earned
	local correctChange = if answer == "Normal" then rules.CorrectNormal else rules.CorrectAnomaly
	local teamSize = math.max(1, team.correct + team.incorrect + team.missed)
	state.threat = math.clamp(state.threat + rules.Progression
		+ (team.correct * correctChange + team.incorrect * rules.Incorrect + team.missed * rules.Missed) / teamSize, 0, 100)
	return true
end

function Session.canSchedule(state: State, now: number, cooldown: number, maxWindows: number): boolean
	return state.stage == "Audits" and state.windows < maxWindows and now - state.lastWindow >= cooldown
end

function Session.beginEncounter(state: State, now: number, seconds: number, dangerous: boolean)
	state.stage, state.deadline, state.dangerous = "Encounter", now + seconds, dangerous
	state.windows += 1
	state.lastWindow = now
end

function Session.endEncounter(state: State)
	if state.stage ~= "Encounter" then return end
	if state.dangerous then state.totals.survived += 1 end
	state.stage, state.deadline, state.dangerous = "Audits", 0, false
end

function Session.beginFinal(state: State, now: number, seconds: number)
	state.stage, state.deadline, state.finalReached = "FinalOverride", now + seconds, true
end

function Session.activateOverride(state: State, now: number): boolean
	if state.stage ~= "FinalOverride" or now >= state.deadline then return false end
	state.stage = "FinalEscape"
	return true
end

function Session.escape(state: State, userId: number, now: number): boolean
	if state.stage ~= "FinalEscape" or now >= state.deadline or state.escaped[userId] then return false end
	state.escaped[userId] = true
	return true
end

function Session.finish(state: State, now: number): boolean
	if state.finishedAt then return false end
	state.stage = if next(state.escaped) then "Victory" else "Defeat"
	state.finishedAt, state.deadline, state.dangerous = now, 0, false
	return true
end

return Session
