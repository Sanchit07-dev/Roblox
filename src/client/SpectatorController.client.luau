--!strict
local Players = game:GetService("Players")
local Input = game:GetService("UserInputService")
local player = Players.LocalPlayer
local hud = player:WaitForChild("PlayerGui"):WaitForChild("Shift13HUD") :: ScreenGui
local canvas = hud:WaitForChild("MainCanvas")
local cycle = Instance.new("TextButton")
cycle.Name = "Spectator"
cycle.AnchorPoint, cycle.Position = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -58)
cycle.Size, cycle.Visible = UDim2.new(0.62, 0, 0, 43), false
cycle.BackgroundColor3 = Color3.fromRGB(22, 41, 41)
cycle.TextColor3 = Color3.fromRGB(194, 227, 213)
cycle.Font, cycle.TextSize, cycle.TextWrapped = Enum.Font.Code, 14, true
cycle.Parent = canvas
local edge = Instance.new("UICorner")
edge.CornerRadius = UDim.new(0, 5)
edge.Parent = cycle
local watched: Player? = nil

local function active(): boolean
	local status = player:GetAttribute("AuditStatus")
	return status ~= nil and status ~= "Alive" and not hud:GetAttribute("SessionResultOpen")
end

local function refresh(nextPlayer: boolean)
	local camera = workspace.CurrentCamera
	local own = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	cycle.Visible = active()
	if not cycle.Visible then
		if watched and camera and own then camera.CameraSubject = own end
		watched = nil
		return
	end
	local candidates = {}
	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= player and other:GetAttribute("AuditStatus") == "Alive" and other.Character
			and other.Character:FindFirstChildOfClass("Humanoid") then table.insert(candidates, other) end
	end
	table.sort(candidates, function(a, b) return a.UserId < b.UserId end)
	if #candidates == 0 then
		if watched and camera and own then camera.CameraSubject = own end
		watched = nil
		cycle.Text = "SPECTATING  /  AWAITING RESULTS"
		return
	end
	local index = if watched then table.find(candidates, watched) else nil
	watched = candidates[if index and nextPlayer then index % #candidates + 1 else index or 1]
	local subject = watched and watched.Character and watched.Character:FindFirstChildOfClass("Humanoid")
	cycle.Text = if watched then "SPECTATING " .. watched.DisplayName .. "  /  NEXT [N]" else "SPECTATING"
	if camera and subject and camera.CameraSubject ~= subject then camera.CameraSubject = subject end
end

cycle.Activated:Connect(function() refresh(true) end)
Input.InputBegan:Connect(function(input, processed)
	if not processed and cycle.Visible and (input.KeyCode == Enum.KeyCode.N or input.KeyCode == Enum.KeyCode.ButtonR1)
		and not hud:GetAttribute("SettingsOpen") then refresh(true) end
end)
player:GetAttributeChangedSignal("AuditStatus"):Connect(function() refresh(false) end)
hud:GetAttributeChangedSignal("SessionResultOpen"):Connect(function() refresh(false) end)
while hud.Parent do
	refresh(false)
	task.wait(0.3)
end
