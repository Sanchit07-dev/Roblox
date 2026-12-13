--!strict
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Doors = {}
type Entry = {
	panel: BasePart, prompt: ProximityPrompt, closed: CFrame, opened: CFrame,
	room: string, title: string, busy: boolean, isOpen: boolean, last: number,
}

function Doors.start(settings: any)
	local entries: {Entry} = {}
	local shift = 0

	local function doorwayOccupied(entry: Entry): boolean
		local bodies = {}
		for _, player in ipairs(Players:GetPlayers()) do
			if player.Character then table.insert(bodies, player.Character) end
		end
		if #bodies == 0 then return false end
		local params = OverlapParams.new()
		params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Include, bodies
		params.MaxParts = 1
		return #Workspace:GetPartBoundsInBox(entry.closed, entry.panel.Size + Vector3.new(2, 0.6, 0.8), params) > 0
	end

	local function move(entry: Entry, opening: boolean)
		entry.busy = true
		entry.panel.CanCollide = false
		local tween = TweenService:Create(entry.panel, TweenInfo.new(settings.DoorTravelSeconds, Enum.EasingStyle.Sine), {
			CFrame = if opening then entry.opened else entry.closed,
		})
		tween.Completed:Once(function(playback)
			tween:Destroy()
			if playback ~= Enum.PlaybackState.Completed or not entry.panel.Parent then return end
			if not opening and doorwayOccupied(entry) then
				move(entry, true)
				return
			end
			entry.isOpen = opening
			entry.busy = false
			entry.panel.CanCollide = not opening
			entry.prompt.ActionText = if opening then "Close door" else "Open door"
			entry.panel:SetAttribute("Open", opening)
		end)
		tween:Play()
	end

	return {
		add = function(panel: BasePart, anchor: BasePart, room: string, title: string)
			local prompt = Instance.new("ProximityPrompt")
			prompt.Name = "DoorPrompt"
			prompt.ObjectText = title
			prompt.ActionText = "Open door"
			prompt.MaxActivationDistance = settings.DoorDistance
			prompt.HoldDuration = .22
			prompt.RequiresLineOfSight = false
			prompt.Parent = anchor
			local entry: Entry = { panel = panel, prompt = prompt, closed = panel.CFrame,
				opened = panel.CFrame * CFrame.new(0,0,panel.Size.Z+.25),
				room = room, title = title, busy = false, isOpen = false, last = -math.huge }
			table.insert(entries, entry)
			panel:SetAttribute("Open", false)
			prompt.Triggered:Connect(function(player: Player)
				local model = player.Character
				local body = model and model:FindFirstChild("HumanoidRootPart")
				local humanoid = model and model:FindFirstChildOfClass("Humanoid")
				local now = time()
				if player.Parent ~= Players or not body or not body:IsA("BasePart") or not humanoid or humanoid.Health <= 0
					or not body:IsDescendantOf(Workspace) or (body.Position-anchor.Position).Magnitude > settings.DoorDistance
					or entry.busy or now-entry.last < settings.DoorCooldown
					or (entry.room=="Room13" and shift < settings.Room13Shift) then return end
				if entry.isOpen and doorwayOccupied(entry) then return end
				entry.last = now
				move(entry, not entry.isOpen)
			end)
		end,
		setShift = function(id: number)
			shift = id
			for _, entry in ipairs(entries) do
				local locked = entry.room == "Room13" and id < settings.Room13Shift
				entry.panel:SetAttribute("Locked", locked)
				if not entry.busy then
					entry.prompt.ActionText = if locked then ("Locked until Shift %d"):format(settings.Room13Shift) elseif entry.isOpen then "Close door" else "Open door"
				end
			end
		end,
	}
end

return Doors
