--!strict
type Station = { prompt: ProximityPrompt, anchor: BasePart, inside: CFrame, outside: CFrame, room: string }
type Occupant = { station: Station, root: BasePart, character: Model, untilAt: number, anchored: boolean,
	parts: { [BasePart]: { collide: boolean, query: boolean, transparency: number } }, decals: { [Decal]: number } }

local Players = game:GetService("Players")
local Hiding = {}

function Hiding.start(stations: { Station }, survival: any, config: any, notify: (Player, string) -> ())
	local occupants: { [Player]: Occupant } = {}
	local reserved: { [Station]: Player } = {}
	local reuse: { [number]: number } = {}
	local grace: { [number]: number } = {}
	local enabled = false
	local shift = 0

	local function release(player: Player, now: number, move: boolean)
		local entry = occupants[player]
		if not entry then return end
		occupants[player], reserved[entry.station] = nil, nil
		reuse[player.UserId], grace[player.UserId] = now + config.Hiding.ReuseDelay, now + config.Hiding.ExitGrace
		if entry.root.Parent then
			if move and player.Character == entry.character and survival.alive(player) then entry.character:PivotTo(entry.station.outside) end
			for part, old in pairs(entry.parts) do part.CanCollide, part.CanQuery, part.Transparency = old.collide, old.query, old.transparency end
			for decal, old in pairs(entry.decals) do decal.Transparency = old end
			entry.root.Anchored = entry.anchored
		end
		player:SetAttribute("AuditHiddenUntil", nil)
		entry.station.prompt.ActionText = "Hide"
	end

	for _, station in ipairs(stations) do
		station.prompt.Triggered:Connect(function(player)
			local now = workspace:GetServerTimeNow()
			local root, character = survival.body(player)
			if not root or not character or not enabled or (root.Position - station.anchor.Position).Magnitude > config.Hiding.Range then return end
			local current = occupants[player]
			if current then
				if current.station == station then release(player, now, true) end
				return
			end
			if root.Position.Z < station.anchor.Position.Z - 0.35 then return end
			local aim = RaycastParams.new()
			aim.RespectCanCollide = true
			aim.FilterType = Enum.RaycastFilterType.Exclude
			local ignored: { Instance } = { station.anchor }
			for _, person in ipairs(Players:GetPlayers()) do
				if person.Character then table.insert(ignored, person.Character) end
			end
			aim.FilterDescendantsInstances = ignored
			if workspace:Raycast(root.Position, station.anchor.Position - root.Position, aim) then return end
			if reserved[station] then notify(player, "This shelter is occupied."); return end
			if now < (reuse[player.UserId] or 0) then notify(player, "Keep moving before hiding again."); return end

			local entry: Occupant = { station = station, character = character, root = root, untilAt = now + config.Hiding.Duration,
				anchored = root.Anchored, parts = {}, decals = {} }
			occupants[player], reserved[station] = entry, player
			root.Anchored = true
			for _, item in ipairs(character:GetDescendants()) do
				if item:IsA("BasePart") then
					entry.parts[item] = { collide = item.CanCollide, query = item.CanQuery, transparency = item.Transparency }
					item.CanCollide, item.CanQuery, item.Transparency = false, false, 1
				elseif item:IsA("Decal") then
					entry.decals[item], item.Transparency = item.Transparency, 1
				end
			end
			character:PivotTo(station.inside)
			station.prompt.ActionText = "Leave shelter / occupied"
			player:SetAttribute("AuditHiddenUntil", entry.untilAt)
		end)
	end

	return {
		setEnabled = function(value: boolean, currentShift: number, now: number)
			if enabled == value and shift == currentShift then return end
			enabled, shift = value, currentShift
			if not enabled then
				for player in pairs(occupants) do release(player, now, true) end
			end
			for _, station in ipairs(stations) do
				station.prompt.Enabled = enabled and (station.room ~= "Room13" or shift >= config.Room13Shift)
			end
		end,
		step = function(now: number)
			for player, entry in pairs(occupants) do
				local root = survival.body(player)
				if root ~= entry.root or now >= entry.untilAt then release(player, now, root == entry.root) end
			end
		end,
		leave = function(player: Player, now: number) release(player, now, false) end,
		protected = function(player: Player, now: number): boolean
			return occupants[player] ~= nil or now < (grace[player.UserId] or 0)
		end,
		reset = function(now: number)
			for player in pairs(occupants) do release(player, now, true) end
			table.clear(reuse)
			table.clear(grace)
		end,
	}
end

return Hiding
