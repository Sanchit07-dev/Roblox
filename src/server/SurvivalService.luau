--!strict
local Survival = {}
export type Status = "Alive" | "Eliminated" | "Escaped" | "Spectating"
type BodyState = {
	anchored: boolean, parts: { [BasePart]: { collide: boolean, query: boolean, transparency: number } },
	decals: { [Decal]: number },
}
type Record = {
	player: Player?, name: string, status: Status, health: number, nextDamage: number,
	death: RBXScriptConnection?, lock: BodyState?, root: BasePart?,
}

function Survival.start(rules: any, onEliminated: (number) -> ())
	local records: { [number]: Record } = {}

	local function publish(record: Record)
		local player = record.player
		if player then
			player:SetAttribute("AuditStatus", record.status)
			player:SetAttribute("AuditHealth", record.health)
		end
	end

	local function unlock(record: Record)
		local lock, root = record.lock, record.root
		if lock and root and root.Parent then
			root.Anchored = lock.anchored
			for part, before in pairs(lock.parts) do
				part.CanCollide, part.CanQuery, part.Transparency = before.collide, before.query, before.transparency
			end
			for decal, previous in pairs(lock.decals) do decal.Transparency = previous end
		end
		record.lock = nil
	end

	local function lockCharacter(record: Record)
		local root = record.root
		if not root or not root.Parent or record.lock then return end
		local lock: BodyState = { anchored = root.Anchored, parts = {}, decals = {} }
		root.Anchored = true
		for _, item in ipairs(root.Parent:GetDescendants()) do
			if item:IsA("BasePart") then
				lock.parts[item] = { collide = item.CanCollide, query = item.CanQuery, transparency = item.Transparency }
				item.CanCollide, item.CanQuery, item.Transparency = false, false, 1
			elseif item:IsA("Decal") then
				lock.decals[item], item.Transparency = item.Transparency, 1
			end
		end
		record.lock = lock
	end

	local function setStatus(record: Record, status: Status)
		record.status = status
		if status == "Alive" then unlock(record) else lockCharacter(record) end
		publish(record)
	end

	local function recordFor(player: Player): Record?
		local record = records[player.UserId]
		return if record and record.player == player then record else nil
	end

	local function alive(player: Player): boolean
		local record = recordFor(player)
		return record ~= nil and record.status == "Alive"
	end

	local function body(player: Player): (BasePart?, Model?)
		local model = player.Character
		local root = model and model:FindFirstChild("HumanoidRootPart")
		local humanoid = model and model:FindFirstChildOfClass("Humanoid")
		if alive(player) and model and model.Parent and root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then
			return root, model
		end
		return nil, nil
	end

	local function attach(player: Player, character: Model, root: BasePart, onDeath: () -> ())
		local record = recordFor(player)
		if not record or player.Character ~= character then return end
		if record.death then record.death:Disconnect() end
		unlock(record)
		record.root = root
		if record.status ~= "Alive" then lockCharacter(record) end
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		record.death = if humanoid then humanoid.Died:Connect(onDeath) else nil
	end

	local function eliminate(player: Player, killBody: boolean?): boolean
		local record = recordFor(player)
		if not record or record.status ~= "Alive" then return false end
		record.health = 0
		setStatus(record, "Eliminated")
		onEliminated(player.UserId)
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if humanoid and killBody ~= false then humanoid.Health = 0 end
		return true
	end

	return {
		join = function(player: Player, eligible: boolean)
			local record = records[player.UserId]
			if not record then
				record = { name = player.Name, status = if eligible then "Alive" else "Spectating",
					health = if eligible then rules.Health else 0, nextDamage = 0 }
				records[player.UserId] = record
			end
			record.player = player
			publish(record)
		end,
		leave = function(player: Player)
			local record = recordFor(player)
			if not record then return end
			if record.death then record.death:Disconnect() end
			unlock(record)
			record.player, record.root, record.death = nil, nil, nil
		end,
		reset = function()
			for _, record in pairs(records) do
				if record.death then record.death:Disconnect() end
				unlock(record)
			end
			table.clear(records)
		end,
		attach = attach,
		alive = alive,
		body = body,
		eliminate = eliminate,
		damage = function(player: Player, now: number)
			local record = recordFor(player)
			if not record or record.status ~= "Alive" or now < record.nextDamage then return end
			record.nextDamage = now + rules.DamageCooldown
			record.health = math.max(0, record.health - rules.Damage)
			if record.health == 0 then eliminate(player) else publish(record) end
		end,
		escape = function(player: Player)
			local record = recordFor(player)
			if record and record.status == "Alive" then setStatus(record, "Escaped") end
		end,
		recover = function(amount: number)
			for _, record in pairs(records) do
				if record.status == "Alive" then
					record.health = math.min(rules.Health, record.health + amount)
					publish(record)
				end
			end
		end,
		alives = function(): { Player }
			local players = {}
			for _, record in pairs(records) do
				if record.player and record.status == "Alive" then table.insert(players, record.player) end
			end
			return players
		end,
		outcomes = function(): { { name: string, status: Status } }
			local outcomes = {}
			for _, record in pairs(records) do
				if record.status ~= "Spectating" then table.insert(outcomes, { name = record.name, status = record.status }) end
			end
			table.sort(outcomes, function(a, b) return a.name < b.name end)
			return outcomes
		end,
	}
end

return Survival
