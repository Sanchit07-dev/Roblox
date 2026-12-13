--!strict
local TweenService = game:GetService("TweenService")
local Reception = require(script.Parent.OfficeManager)

local Manager = {}
type Reset = () -> ()

function Manager.start(props: { [string]: Instance })
	local restore: Reset? = nil
	local function edit(target: any, changes: { [string]: any }): Reset
		local baseline = {}
		for key, value in pairs(changes) do
			baseline[key] = target[key]
			target[key] = value
		end
		return function()
			for key, value in pairs(baseline) do target[key] = value end
		end
	end
	local function move(key: string, offset: CFrame): Reset
		local p = props[key] :: BasePart
		return edit(p,{ CFrame = p.CFrame * offset })
	end
	local function reception(category: string): Reset
		Reception.ApplyAnomaly(category)
		return Reception.SetBaseline
	end

	local handlers: { [string]: () -> Reset } = {
		reception_clock = function() return reception("ClockTime") end,
		reception_crt = function() return reception("TerminalError") end,
		reception_chair = function() return move("reception_chair",CFrame.new(-4,0,-1)*CFrame.Angles(0,.65,0)) end,
		reception_art = function() return reception("PaintingChange") end,
		corridor_service = function() return move("corridor_service",CFrame.new(.12,0,1.6)*CFrame.Angles(0,-1.18,0)*CFrame.new(0,0,-1.6)) end,
		corridor_light = function()
			local light = props.corridor_light :: SurfaceLight
			local tint = Color3.fromRGB(240,166,91)
			local resetColor = edit(light,{ Color = tint, Brightness = light.Brightness*.7 })
			local resetHousing = edit(light.Parent,{ Color = tint })
			local tween = TweenService:Create(light,TweenInfo.new(2.6,Enum.EasingStyle.Sine,Enum.EasingDirection.InOut,-1,true),{Brightness = light.Brightness*.52})
			tween:Play()
			return function() tween:Cancel(); tween:Destroy(); resetColor(); resetHousing() end
		end,
		corridor_sign = function() return edit(props.corridor_sign,{Text="RECEPTION ←\nRETURN TO AUDIT TERMINAL",TextColor3=Color3.fromRGB(225,174,110)}) end,
		storage_box = function() return move("storage_box",CFrame.new(0,2.65,0)*CFrame.Angles(.1,0,.32)) end,
		storage_cabinet = function() return move("storage_cabinet",CFrame.new(3.3,0,-2.2)*CFrame.Angles(0,.44,0)) end,
		storage_radio = function() return edit(props.storage_radio,{Transparency=1}) end,
		break_chair = function() return move("break_chair",CFrame.new(2.25,3.04,-4.1)*CFrame.Angles(0,.45,0)) end,
		break_calendar = function() return edit(props.break_calendar,{Text="NOVEMBER 1987\n29  30  31  32  33"}) end,
		break_cup = function()
			local fridge = props.break_fridge :: BasePart
			return edit(props.break_cup,{CFrame=fridge.CFrame*CFrame.new(-.8,fridge.Size.Y/2+.24,1.12)})
		end,
		security_monitor = function() return edit(props.security_monitor,{Text="CAM 02\nDO NOT TURN AROUND",TextColor3=Color3.fromRGB(255,125,115)}) end,
		security_photo = function() return move("security_photo", CFrame.Angles(0,0,math.pi)) end,
		security_log = function() return edit(props.security_log,{Text="LOG / SHIFT 04\n25:61 • ALL PRESENT"}) end,
		restricted_cover = function() return move("restricted_cover",CFrame.new(-3.4,0,-2.1)*CFrame.Angles(0,.48,0)) end,
		restricted_device = function()
			local meter = edit(props.restricted_device,{Material=Enum.Material.Neon,Color=Color3.fromRGB(118,76,142)})
			local label = edit(props.restricted_readout,{Text="LIVE TERMINAL\n480 V",TextColor3=Color3.fromRGB(255,188,224)})
			return function() label(); meter() end
		end,
		restricted_mark = function() return edit(props.restricted_mark,{Visible=true}) end,
	}
	local function reset()
		if restore then restore(); restore=nil end
	end

	return {
		reset = reset,
		apply = function(id: string?)
			reset()
			if id then restore = assert(handlers[id], "Unknown anomaly behavior "..id)() end
		end,
	}
end

return Manager
