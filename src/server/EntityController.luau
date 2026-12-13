--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.SessionConfig)
local Building = require(ReplicatedStorage.BuildingConfig)
local Navigation = require(script.Parent.EntityNavigation)
local Entity = {}

local floor = Building.Layout.FloorY
local tuning = Config.Entity

local function rig(parent: Instance, at: Vector3)
	local model = Instance.new("Model")
	model.Name = "The Auditor"
	local dark, jacket, linen = Color3.fromRGB(24, 28, 29), Color3.fromRGB(48, 54, 51), Color3.fromRGB(169, 169, 144)
	local function piece(name: string, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material?): Part
		local part = Instance.new("Part")
		part.Name, part.Size, part.CFrame, part.Color = name, size, CFrame.new(at) * offset, color
		part.Material = material or Enum.Material.SmoothPlastic
		part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
		part.CastShadow = false
		part.Parent = model
		return part
	end
	local origin = piece("Pivot", Vector3.one * 0.1, CFrame.identity, dark)
	origin.Transparency = 1
	model.PrimaryPart = origin
	piece("Overcoat", Vector3.new(2, 2.35, 0.84), CFrame.new(0, 4.08, 0), jacket)
	piece("Shirt", Vector3.new(0.76, 1.65, 0.15), CFrame.new(0, 4.33, -0.43), linen)
	piece("Tie", Vector3.new(0.27, 1.4, 0.09), CFrame.new(0, 4.31, -0.54), dark)
	piece("Head", Vector3.new(0.9, 1.12, 0.83), CFrame.new(0, 5.75, 0), dark)
	for index = 1, 3 do
		piece("Face scan", Vector3.new(0.72, 0.025, 0.035), CFrame.new(0, 5.68 + index * 0.13, -0.43),
			Color3.fromRGB(94, 126, 108), Enum.Material.Neon)
	end
	local limbs = {}
	for _, side in ipairs({-1, 1}) do
		local arm = piece("Sleeve", Vector3.new(0.4, 2.7, 0.5), CFrame.new(side * 1.24, 3.82, 0), jacket)
		local hand = piece("Hand", Vector3.new(0.35, 0.47, 0.36), CFrame.new(side * 1.24, 2.36, 0), linen)
		local leg = piece("Trouser leg", Vector3.new(0.53, 2.69, 0.56), CFrame.new(side * 0.52, 1.65, 0), dark)
		local foot = piece("Shoe", Vector3.new(0.6, 0.34, 0.85), CFrame.new(side * 0.52, 0.21, -0.11), dark)
		table.insert(limbs, { arm = arm, hand = hand, leg = leg, foot = foot, side = side })
	end
	model.Parent = parent
	return model, limbs
end

local function points(): { Vector3 }
	local l = Building.Layout
	local start = -l.ReceptionDepth / 2
	local candidates = {}
	for _, distance in ipairs({ l.CorridorLength - 9, l.FarDoor - 42, l.FarDoor + 17, l.NearDoor + 34, l.NearDoor - 30, 10, l.CorridorLength * 0.52 }) do
		table.insert(candidates, Vector3.new(0, floor, start - distance))
	end
	return candidates
end

local function paramsForCharacters(): RaycastParams
	local params = RaycastParams.new()
	params.RespectCanCollide = true
	params.IgnoreWater = true
	local ignored: { Instance } = {}
	for _, player in ipairs(Players:GetPlayers()) do
		if player.Character then table.insert(ignored, player.Character) end
	end
	params.FilterDescendantsInstances = ignored
	params.FilterType = Enum.RaycastFilterType.Exclude
	return params
end

function Entity.spawn(parent: Instance, survival: any, hiding: any, now: number, mode: string, level: number)
	local final = mode == "Final"
	local passive = mode == "Sighting"
	local minimum = if final then tuning.FinalSpawnClearance else tuning.SpawnClearance
	local patrol = points()
	local spawn: Vector3? = nil
	for _, candidate in ipairs(patrol) do
		local clear = true
		for _, player in ipairs(survival.alives()) do
			local root = survival.body(player)
			if root and (root.Position - candidate).Magnitude < minimum then clear = false; break end
		end
		if clear then
			local box = OverlapParams.new()
			box.RespectCanCollide, box.MaxParts = true, 1
			local center = CFrame.new(candidate + Vector3.new(0, tuning.Height / 2, 0))
			if #Workspace:GetPartBoundsInBox(center, Vector3.new(2.9, 5.6, 2.9), box) == 0 then spawn = candidate; break end
		end
	end
	if not spawn then return nil end

	local position: Vector3 = spawn
	local model, limbs = rig(parent, position)
	local facing = Vector3.new(0, 0, 1)
	local navigation = Navigation.start(tuning)
	local state = "Manifesting"
	local stateUntil, lastAt = now + Config.Encounter.Warning, now
	local lastSeen: Vector3? = nil
	local target: Player? = nil
	local patrolIndex = 1
	local retreatAt: number? = nil
	local stillSince = now

	local function setState(value: string)
		if state == value then return end
		state = value
		model:SetAttribute("State", state)
	end
	model:SetAttribute("State", state)

	local function visible(root: BasePart, view: RaycastParams): boolean
		local origin = position + Vector3.new(0, 4.65, 0)
		local goal = root.Position + Vector3.new(0, 0.35, 0)
		return Workspace:Raycast(origin, goal - origin, view) == nil
	end

	local function candidateTarget(t: number, view: RaycastParams): (Player?, BasePart?)
		local nearest: Player?, nearestRoot: BasePart?
		local best = math.huge
		for _, player in ipairs(survival.alives()) do
			local root = survival.body(player)
			if root and not hiding.protected(player, t) then
				local zone = Building.roomAt(root.Position.X, root.Position.Z)
				local safe = not final and zone and zone.id == "Reception"
				local distance = (root.Position - position).Magnitude
				local velocity = root.AssemblyLinearVelocity
				local noisy = Vector3.new(velocity.X, 0, velocity.Z).Magnitude >= tuning.MovementThreshold
				local limit = tuning.Detection * (if noisy or player == target then 1 else tuning.QuietFactor)
					+ (if player:GetAttribute("FlashlightEnabled") then tuning.FlashlightBonus else 0)
				if not safe and distance < best and distance <= limit and visible(root, view) then
					nearest, nearestRoot, best = player, root, distance
				end
			end
		end
		return nearest, nearestRoot
	end

	local function despawn()
		if state == "Despawn" then return end
		setState("Despawn")
		navigation.stop()
		model:Destroy()
	end

	local function animate(nowAt: number, moving: boolean)
		local pose = CFrame.lookAt(position, position + facing)
		model:PivotTo(pose)
		local swing = math.sin(nowAt * (if moving then 7 else 1.7)) * (if moving then 0.48 else 0.09)
		for _, limb in ipairs(limbs) do
			local side, angle = limb.side, swing * limb.side
			local shoulder = pose * CFrame.new(side * 1.24, 5.15, 0) * CFrame.Angles(angle, 0, 0)
			limb.arm.CFrame, limb.hand.CFrame = shoulder * CFrame.new(0, -1.34, 0), shoulder * CFrame.new(0, -2.84, 0)
			local hip = pose * CFrame.new(side * 0.52, 3, 0) * CFrame.Angles(-angle, 0, 0)
			limb.leg.CFrame, limb.foot.CFrame = hip * CFrame.new(0, -1.35, 0), hip * CFrame.new(0, -2.79, -0.11)
		end
	end

	return {
		step = function(t: number, retreat: boolean): boolean
			if state == "Despawn" then return false end
			local delta = math.clamp(t - lastAt, 0, 0.24)
			lastAt = t
			if retreat and not retreatAt then
				retreatAt = t + Config.Encounter.Retreat
				setState("Retreat")
			end
			if retreatAt and t >= retreatAt then despawn(); return false end
			if state == "Manifesting" and t >= stateUntil then setState("Patrol") end
			if state == "Manifesting" or passive then animate(t, false); return true end

			local view = paramsForCharacters()
			local destination: Vector3? = nil
			local speed = tuning.PatrolSpeed
			if state == "Retreat" then
				destination = spawn
			else
				local player, root = candidateTarget(t, view)
				if player and root then
					if target ~= player and state ~= "Chase" then
						stateUntil = t + 0.65
						setState("Investigate")
					end
					target, lastSeen = player, root.Position
					if state ~= "Investigate" or t >= stateUntil then setState("Chase") end
					destination = root.Position
					if state == "Chase" then
						speed = tuning.ChaseSpeed + (if level == 5 then tuning.CriticalBonus else 0)
						if (root.Position - position).Magnitude <= tuning.DamageRange + 1.4
							and (root.Position - position - Vector3.new(0, 2.75, 0)).Magnitude <= tuning.DamageRange then
							survival.damage(player, t)
						end
					end
				elseif target then
					target, stateUntil = nil, t + tuning.SearchSeconds
					setState("Search")
				end
				if not destination and state == "Search" then
					if t < stateUntil then destination = lastSeen else setState("Patrol") end
				end
				if not destination and state == "Patrol" then
					local point = patrol[patrolIndex]
					if (point - position).Magnitude < 2 or t - stillSince > tuning.InvestigateSeconds then
						patrolIndex = patrolIndex % #patrol + 1
						point, stillSince = patrol[patrolIndex], t
					end
					destination = point
				end
			end
			local movement = if destination then navigation.step(t, position, destination, speed, delta, view) else Vector3.zero
			local moving = movement.Magnitude > 0.001
			if moving then
				position, facing, stillSince = position + movement, movement.Unit, t
			end
			animate(t, moving)
			return true
		end,
		destroy = despawn,
	}
end

return Entity
