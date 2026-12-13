--!strict
-- A single round-scoped deadline. Neither cues nor intensity change OfficeManager.
local AtmosphereDirector = {}

function AtmosphereDirector.start(parent: Folder, config: any)
	local remote = Instance.new("RemoteEvent")
	remote.Name = "AtmosphereCue"
	remote.Parent = parent
	local rng = Random.new()
	local activeId: number? = nil
	local deadline = math.huge
	local previous = ""

	return function(now: number, phase: string, roundId: number, shift: number, threatLevel: number)
		if phase ~= "Active" then
			activeId = nil
			deadline = math.huge
			return
		end

		local tier = config.Progression[#config.Progression]
		for _, option in ipairs(config.Progression) do
			if shift <= option.last then
				tier = option
				break
			end
		end
		if activeId ~= roundId then
			activeId = roundId
			deadline = now + rng:NextNumber(tier.min, tier.max) / (1 + (threatLevel - 1) * 0.09)
			previous = ""
		end
		if now < deadline then
			return
		end

		deadline = now + math.max(config.Cooldown + config.CueDuration, rng:NextNumber(tier.min, tier.max) / (1 + (threatLevel - 1) * 0.09))
		if rng:NextNumber() > math.min(1, tier.probability + (threatLevel - 1) * 0.04) then
			return
		end

		local candidates = {}
		local totalWeight = 0
		for _, cue in ipairs(config.Events) do
			if cue.minShift <= shift and cue.key ~= previous and cue.weight > 0 then
				totalWeight += cue.weight
				table.insert(candidates, { definition = cue, upper = totalWeight })
			end
		end
		if totalWeight == 0 then
			previous = ""
			return
		end
		local roll = rng:NextNumber(0, totalWeight)
		for _, entry in ipairs(candidates) do
			if roll <= entry.upper then
				local cue = entry.definition
				previous = cue.key
				remote:FireAllClients(roundId, cue.key, tier.gain, now)
				return
			end
		end
	end
end

return AtmosphereDirector
