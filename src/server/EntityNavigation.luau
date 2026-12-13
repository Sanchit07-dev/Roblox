--!strict
local PathfindingService = game:GetService("PathfindingService")
local Workspace = game:GetService("Workspace")

local Navigation = {}
export type Navigator = {
	step: (number, Vector3, Vector3, number, number, RaycastParams) -> Vector3,
	stop: () -> (),
}

function Navigation.start(config: any): Navigator
	local waypoints: { PathWaypoint } = {}
	local index, nextRequest = 0, 0
	local requestTarget: Vector3? = nil
	local path: Path? = nil
	local blocked: RBXScriptConnection? = nil
	local computing, stopped = false, false
	local directSize = Vector3.new(config.Radius * 2, config.Height - 0.65, config.Radius * 2)

	local function clearPath()
		if blocked then blocked:Disconnect(); blocked = nil end
		if path then path:Destroy(); path = nil end
		table.clear(waypoints)
		index = 0
	end

	local function request(now: number, from: Vector3, destination: Vector3)
		if stopped or computing or now < nextRequest then return end
		nextRequest, computing, requestTarget = now + config.Refresh, true, destination
		task.spawn(function()
			-- Leave clearance for the swept box at door jambs and around corners.
			local candidate = PathfindingService:CreatePath({
				AgentRadius = math.ceil(config.Radius + 1), AgentHeight = config.Height, AgentCanJump = false, WaypointSpacing = 4,
			})
			local offset = Vector3.new(0, 1.3, 0)
			local success = pcall(function() candidate:ComputeAsync(from + offset, destination + offset) end)
			computing = false
			if stopped or not success or candidate.Status ~= Enum.PathStatus.Success then
				candidate:Destroy()
				return
			end
			clearPath()
			path, waypoints, index = candidate, candidate:GetWaypoints(), 2
			blocked = candidate.Blocked:Connect(function(waypoint)
				if path == candidate and waypoint >= index then clearPath() end
			end)
		end)
	end

	local function flat(delta: Vector3): Vector3
		return Vector3.new(delta.X, 0, delta.Z)
	end

	local function sweep(from: Vector3, delta: Vector3, params: RaycastParams): boolean
		if delta.Magnitude < 0.02 then return true end
		local center = from + Vector3.new(0, config.Height / 2, 0)
		return Workspace:Blockcast(CFrame.new(center), directSize, delta, params) == nil
	end

	return {
		step = function(now, from, destination, speed, delta, params)
			local direction = flat(destination - from)
			local distance = direction.Magnitude
			if distance < 0.18 then return Vector3.zero end
			if sweep(from, direction, params) then
				return direction.Unit * math.min(distance, speed * delta)
			end
			if index == 0 or not requestTarget or flat(destination - requestTarget).Magnitude >= 3 then
				request(now, from, destination)
			end
			while index > 0 and waypoints[index] do
				local heading = flat(waypoints[index].Position - from)
				if heading.Magnitude >= 0.32 then
					local step = heading.Unit * math.min(heading.Magnitude, speed * delta)
					if sweep(from, step, params) then return step end
					clearPath()
					break
				end
				index += 1
			end
			if index > #waypoints then clearPath() end
			request(now, from, destination)
			return Vector3.zero
		end,
		stop = function()
			stopped = true
			clearPath()
		end,
	}
end

return Navigation
