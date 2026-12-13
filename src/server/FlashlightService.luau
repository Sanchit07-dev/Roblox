--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local rules = require(ReplicatedStorage:WaitForChild("AtmosphereConfig") :: ModuleScript).Flashlight
local Battery = require(script.Parent.FlashlightBattery)

type Record = {
	player: Player,
	enabled: boolean,
	charge: number,
	lastToggle: number,
	lastAim: number,
}

local function headOf(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local head = character and character:FindFirstChild("Head")
	if character and character:IsDescendantOf(Workspace) and humanoid and humanoid.Health > 0 and head and head:IsA("BasePart") then
		return head
	end
	return nil
end

local function publish(record: Record)
	local player = record.player
	local battery = math.ceil(record.charge / rules.MaxBattery * 100)
	if player:GetAttribute("FlashlightBattery") ~= battery then
		player:SetAttribute("FlashlightBattery", battery)
	end
	if player:GetAttribute("FlashlightEnabled") ~= record.enabled then
		player:SetAttribute("FlashlightEnabled", record.enabled)
	end
end

local FlashlightService = {}

function FlashlightService.start(folder: Folder)
	local records: { [number]: Record } = {}
	local recent: { [number]: number } = {}
	local recentOrder: { number } = {}
	local activeRound = 0
	local phase = "WaitingForPlayers"
	local lastUpdate = Workspace:GetServerTimeNow()
	local toggle = Instance.new("RemoteEvent")
	toggle.Name = "SetFlashlight"
	local aim = Instance.new("UnreliableRemoteEvent")
	aim.Name = "FlashlightAim"

	local function step(now: number, nextPhase: string?, roundId: number?)
		if roundId and roundId ~= activeRound then
			activeRound = roundId
			table.clear(recent)
			table.clear(recentOrder)
		end
		local elapsed = math.max(0, now - lastUpdate)
		lastUpdate = now
		for _, record in pairs(records) do
			record.charge = Battery.integrate(record.charge, record.enabled, phase, elapsed, rules)
			if record.charge <= 0 or (record.enabled and (not headOf(record.player)
				or record.player:GetAttribute("AuditStatus") ~= "Alive" or record.player:GetAttribute("AuditHiddenUntil") ~= nil)) then
				record.enabled = false
			end
			publish(record)
		end
		phase = nextPhase or phase
	end

	toggle.OnServerEvent:Connect(function(player: Player, requested: unknown)
		local record = records[player.UserId]
		if not record or record.player ~= player or player.Parent ~= Players or typeof(requested) ~= "boolean" or player:GetAttribute("AuditStatus") ~= "Alive"
			or player:GetAttribute("AuditHiddenUntil") ~= nil then
			return
		end
		local now = Workspace:GetServerTimeNow()
		if now - record.lastToggle < rules.ToggleCooldown then
			return
		end
		record.lastToggle = now
		step(now)
		record.enabled = requested and record.charge > 0 and headOf(player) ~= nil
		publish(record)
	end)

	aim.OnServerEvent:Connect(function(player: Player, raw: unknown)
		local record = records[player.UserId]
		if not record or record.player ~= player or not record.enabled or typeof(raw) ~= "Vector3" then
			return
		end
		local now = Workspace:GetServerTimeNow()
		if now - record.lastAim < rules.AimInterval * 0.7 then
			return
		end
		record.lastAim = now
		local origin = headOf(player)
		-- These positive comparisons also reject NaN and infinite components.
		local magnitude = raw.Magnitude
		if not origin or not (magnitude >= 0.98 and magnitude <= 1.02) then
			return
		end
		for _, recipient in pairs(records) do
			local head = if recipient.player ~= player then headOf(recipient.player) else nil
			if head and (head.Position - origin.Position).Magnitude <= rules.Range + 20 then
				aim:FireClient(recipient.player, player, raw.Unit)
			end
		end
	end)

	toggle.Parent = folder
	aim.Parent = folder

	return {
		step = step,
		reset = function()
			table.clear(recent)
			table.clear(recentOrder)
			for _, record in pairs(records) do
				record.charge, record.enabled = rules.MaxBattery, false
				publish(record)
			end
		end,
		add = function(player: Player)
			local existing = records[player.UserId]
			local record = {
				player = player,
				enabled = false,
				charge = if existing then existing.charge else recent[player.UserId] or rules.MaxBattery,
				lastToggle = -math.huge,
				lastAim = -math.huge,
			}
			records[player.UserId] = record
			publish(record)
		end,
		remove = function(player: Player)
			local record = records[player.UserId]
			if record and record.player == player then
				records[player.UserId] = nil
				if not recent[player.UserId] then
					if #recentOrder == 32 then
						recent[table.remove(recentOrder, 1)] = nil
					end
					table.insert(recentOrder, player.UserId)
				end
				recent[player.UserId] = record.charge
			end
		end,
	}
end

return FlashlightService
